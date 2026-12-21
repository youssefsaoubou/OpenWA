#!/usr/bin/env bash
# Install a reviewed copy on the host; CI only supplies an image digest over stdin.
set -euo pipefail
umask 077
project_dir=/var/www/OpenWA
state_dir=/var/lib/openwa-deploy
backup_hook=/usr/local/sbin/openwa-predeploy-backup
service=openwa-api
base="$project_dir/docker-compose.yml"
override="$state_dir/image.override.yml"
docker=(/usr/bin/docker --host unix:///var/run/docker.sock)
die() { printf '%s\n' "$*" >&2; exit 1; }

[[ $# -eq 0 ]] || die 'This command takes no arguments.'
IFS= read -r -t 10 image || die 'No image received.'
[[ "$image" =~ ^ghcr\.io/youssefsaoubou/openwa@sha256:[0-9a-f]{64}$ ]] || die 'Expected a digest from the OpenWA fork.'
[[ -d "$state_dir" && -f "$base" ]] || die 'Deploy state directory or Compose file is missing.'
exec 9>"$state_dir/deploy.lock"
flock -n 9 || die 'Another OpenWA rollout is running.'

labels=$("${docker[@]}" inspect --format '{{index .Config.Labels "com.docker.compose.project"}}|{{index .Config.Labels "com.docker.compose.project.working_dir"}}|{{index .Config.Labels "com.docker.compose.service"}}|{{index .Config.Labels "com.docker.compose.project.config_files"}}' "$service")
IFS='|' read -r project working_dir compose_service files <<<"$labels"
[[ "$project" =~ ^[a-z0-9][a-z0-9_-]*$ && "$working_dir" == "$project_dir" && "$compose_service" == "$service" ]] ||
  die 'The existing container does not match the expected Compose service.'
[[ "$files" == "$base" || "$files" == "$base,$override" ]] ||
  die 'Active Compose files changed; review them before deploying.'
health=$("${docker[@]}" inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$service")
[[ "$health" == healthy ]] || die 'Current engine is not healthy; investigate before deploying.'

"${docker[@]}" pull "$image"
current=$("${docker[@]}" inspect --format '{{.Image}}' "$service")
target=$("${docker[@]}" image inspect --format '{{.Id}}' "$image")
if [[ "$current" == "$target" && -f "$override" ]] && grep -Fxq "    image: $image" "$override"; then
  printf '%s\n' 'OpenWA is already running this digest and is healthy.'
  exit 0
fi
[[ -x "$backup_hook" ]] || die 'Install and test the OpenWA backup hook before deploying.'
"$backup_hook"

cd "$project_dir"
tmp=$(mktemp "$state_dir/image.XXXXXX.yml")
trap 'rm -f -- "$tmp"' EXIT
printf 'services:\n  openwa-api:\n    image: %s\n' "$image" >"$tmp"
compose=("${docker[@]}" compose --project-directory "$project_dir" -p "$project" -f "$base")
"${compose[@]}" -f "$tmp" config --quiet
printf '%s\n' "$current" >"$state_dir/previous-image-id"
mv -f -- "$tmp" "$override"
# Do not auto-rollback: startup may have already migrated persistent state.
"${compose[@]}" -f "$override" up -d --no-deps --no-build --pull never --wait --wait-timeout 180 "$service" ||
  die 'OpenWA did not become ready. Inspect its logs and migration state before rolling back.'
actual=$("${docker[@]}" inspect --format '{{.Image}}' "$service")
health=$("${docker[@]}" inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$service")
[[ "$actual" == "$target" && "$health" == healthy ]] || die 'Image or health verification failed after rollout.'
printf '%s\n' "$image" >"$state_dir/last-healthy-image"
printf 'OpenWA ready: %s\n' "$image"
