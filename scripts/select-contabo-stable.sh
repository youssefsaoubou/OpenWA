#!/usr/bin/env bash
# Read-only selection of a tested fork main commit corresponding to an upstream stable release.
set -euo pipefail
repo=youssefsaoubou/OpenWA
upstream=rmyndharis/OpenWA
upstream_url=https://github.com/$upstream.git
[[ "${GITHUB_REPOSITORY:-}" == "$repo" ]] || { echo 'Only the OpenWA fork may select deployments.' >&2; exit 1; }
: "${GITHUB_OUTPUT:?}"
skip() { printf '%s\n' "$*"; exit 0; }
stable='^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'
release=$(gh api "repos/$upstream/releases/latest")
tag=$(jq -er 'select(.draft == false and .prerelease == false) | .tag_name' <<<"$release")
[[ "$tag" =~ $stable ]] || skip 'The latest upstream release is not a stable version.'
git fetch --no-tags "$upstream_url" refs/heads/main
upstream_main=$(git rev-parse FETCH_HEAD)
git fetch --no-tags "$upstream_url" "refs/tags/$tag"
release_commit=$(git rev-parse 'FETCH_HEAD^{commit}')
git merge-base --is-ancestor "$release_commit" "$upstream_main" || skip 'Release tag is not on upstream main.'
fork_main=$(git rev-parse HEAD)
candidate=''
# Follow the fork main first-parent history, not the upstream commits merged into it.
# Select only a commit whose common upstream history ends EXACTLY at the stable tag.
# If a sync combined post-release upstream changes, there may be no safe stable candidate.
while IFS= read -r revision; do
  common=$(git merge-base "$revision" "$upstream_main") || continue
  if [[ "$common" == "$release_commit" ]]; then
    version=$(git show "$revision:package.json" | jq -er '.version')
    if [[ "v$version" == "$tag" ]]; then candidate=$revision; break; fi
  elif git merge-base --is-ancestor "$common" "$release_commit"; then
    break
  fi
done < <(git rev-list --first-parent --max-count=300 "$fork_main")
[[ -n "$candidate" ]] || skip "No exact stable fork commit for $tag; waiting for a compatible sync."
check_run() {
  local workflow=$1 required=$2 runs
  runs=$(gh api "repos/$repo/actions/workflows/$workflow/runs?branch=main&event=push&head_sha=$candidate&per_page=10")
  jq -e --arg sha "$candidate" --arg required "$required" '
    [.workflow_runs[] | select(.head_sha == $sha and .event == "push" and .head_branch == "main")] | first
    | if . == null then $required == "false" else .status == "completed" and .conclusion == "success" end
  ' <<<"$runs" >/dev/null
}
check_run ci.yml true || skip "CI has not passed for $candidate."
check_run codeql.yml true || skip "CodeQL has not passed for $candidate."
# Keep the SDK check required on the same paths as sdk-ci.yml. A failed triggered run always blocks.
sdk_required=false
changed=$(git diff --name-only --no-renames "$candidate^1" "$candidate")
if grep -E '^sdk/|^\.github/workflows/sdk-ci\.yml$|^\.trivyignore$|^scripts/install-trivy\.sh$|^src/(.*/)?dto/|^src/.*\.controller\.ts$|^src/.*\.service\.ts$|^src/engine/interfaces/whatsapp-engine\.interface\.ts$' <<<"$changed" > /dev/null; then
  sdk_required=true
fi
check_run sdk-ci.yml "$sdk_required" || skip "SDK CI has not passed for $candidate."
printf 'tag=%s\nsha=%s\nrelease_sha=%s\n' "$tag" "$candidate" "$release_commit" >> "$GITHUB_OUTPUT"
printf 'Selected stable %s: tested fork commit %s (upstream %s).\n' "$tag" "$candidate" "$release_commit"
