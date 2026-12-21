#!/usr/bin/env bash
# Install a reviewed copy outside the checkout. Only the release tag and SHA arrive on stdin.
set -euo pipefail
umask 077
project_dir=/var/www/OpenWA
state_dir=/var/lib/openwa-deploy
backup_hook=/usr/local/sbin/openwa-predeploy-backup
service=openwa-api
base="$project_dir/docker-compose.yml"
docker=(/usr/bin/docker --host unix:///var/run/docker.sock)
die() { printf '%s\n' "$*" >&2; exit 1; }

[[ $# -eq 0 ]] || die 'This command takes no arguments.'
IFS=' ' read -r -t 10 tag target extra || die 'No release received.'
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ && "$target" =~ ^[0-9a-f]{40}$ && -z "$extra" ]] ||
  die 'Expected a stable release tag and exact Git commit.'
[[ -d "$state_dir" && -f "$base" ]] || die 'Deploy state directory or Compose file is missing.'
[[ -x "$backup_hook" ]] || die 'Install and test the OpenWA backup hook before deploying.'
exec 9>"$state_dir/deploy.lock"
flock -n 9 || die 'Another OpenWA rollout is running.'

labels=$("${docker[@]}" inspect --format '{{index .Config.Labels "com.docker.compose.project"}}|{{index .Config.Labels "com.docker.compose.project.working_dir"}}|{{index .Config.Labels "com.docker.compose.service"}}|{{index .Config.Labels "com.docker.compose.project.config_files"}}' "$service")
IFS='|' read -r project working_dir compose_service files <<<"$labels"
[[ "$project" =~ ^[a-z0-9][a-z0-9_-]*$ && "$working_dir" == "$project_dir" && "$compose_service" == "$service" && "$files" == "$base" ]] ||
  die 'Active Compose setup does not match the verified single-file OpenWA service.'
health=$("${docker[@]}" inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$service")
[[ "$health" == healthy ]] || die 'Current engine is not healthy; investigate before deploying.'

cd "$project_dir"
[[ "$(git symbolic-ref --quiet --short HEAD)" == main ]] || die 'Production must have main checked out.'
[[ -z "$(git status --porcelain --untracked-files=no)" ]] || die 'Production has tracked edits; review them before deploying.'
origin=$(git remote get-url origin)
[[ "$origin" =~ ^(https://github\.com/|git@github\.com:|ssh://git@github\.com/)youssefsaoubou/OpenWA(\.git)?$ ]] ||
  die 'Production origin is not the OpenWA fork.'
git fetch --no-tags origin "refs/tags/$tag"
tag_object=$(git rev-parse FETCH_HEAD)
release_commit=$(git rev-parse 'FETCH_HEAD^{commit}')
[[ "$tag_object" == "$target" || "$release_commit" == "$target" ]] || die 'Release tag does not match the tested SHA.'
target=$release_commit
git fetch --no-tags origin refs/heads/main
git merge-base --is-ancestor "$target" FETCH_HEAD || die 'Release is not on fork main.'
git merge-base --is-ancestor HEAD "$target" || die 'Deploy would go backward or overwrite divergent work.'
if git cat-file -e "$target:.env" 2>/dev/null; then die 'Refusing a release that tracks .env.'; fi

compose=("${docker[@]}" compose --project-directory "$project_dir" -p "$project" -f "$base")
previous=$("${docker[@]}" inspect --format '{{.Image}}' "$service")
if [[ -f "$state_dir/last-healthy-release" ]] &&
   grep -Fxq "$tag $target $previous" "$state_dir/last-healthy-release"; then
  printf '%s\n' 'OpenWA is already on this healthy release.'
  exit 0
fi
git -c core.hooksPath=/dev/null merge --ff-only "$target"
[[ "$(git rev-parse HEAD)" == "$target" ]] || die 'Checkout does not match the tested release.'
"${compose[@]}" config --quiet
# Building changes the local image tag, not the running container.
"${compose[@]}" build "$service"
image=$("${compose[@]}" config --images "$service")
[[ -n "$image" && "$image" != *$'\n'* ]] || die 'Expected one Compose image for openwa-api.'
built=$("${docker[@]}" image inspect --format '{{.Id}}' "$image")
"$backup_hook"
printf '%s\n' "$previous" >"$state_dir/previous-image-id"
# Do not auto-rollback: startup may have already migrated persistent state.
"${compose[@]}" up -d --no-deps --no-build --pull never --wait --wait-timeout 180 "$service" ||
  die 'OpenWA did not become ready. Inspect logs and migrations before rolling back.'
actual=$("${docker[@]}" inspect --format '{{.Image}}' "$service")
health=$("${docker[@]}" inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$service")
[[ "$actual" == "$built" && "$health" == healthy ]] || die 'Image or health verification failed after rollout.'
printf '%s %s %s\n' "$tag" "$target" "$actual" >"$state_dir/last-healthy-release"
printf 'OpenWA ready: %s (%s)\n' "$tag" "$target"
