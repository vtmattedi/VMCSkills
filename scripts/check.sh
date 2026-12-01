#!/usr/bin/env bash
# Run from a linked skill's resolved VMCSkills checkout, not the target project.
set -euo pipefail
mode=auto
force=0
for arg in "$@"; do
  case "$arg" in
    --check-only) mode=check ;;
    --force) force=1 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$repo"
report() { printf 'VMC_BOOTSTRAP status=%s\n' "$1"; }
skip() { report "$1"; exit 0; }
[[ "$(git rev-parse --show-toplevel 2>/dev/null)" == "$repo" ]] || skip invalid-checkout
branch="$(git symbolic-ref --quiet --short HEAD)" || skip detached
case "$branch" in main|feat/engineering-skills-v1) ;; *) skip unsupported-channel ;; esac
upstream="$(git rev-parse --symbolic-full-name '@{upstream}' 2>/dev/null)" || skip no-upstream
[[ "$upstream" == "refs/remotes/origin/$branch" ]] || skip unexpected-upstream
remote="$(git remote get-url origin 2>/dev/null)" || skip unexpected-remote
case "$remote" in
  https://github.com/vtmattedi/VMCSkills|https://github.com/vtmattedi/VMCSkills.git|git@github.com:vtmattedi/VMCSkills.git|git@github.com:vtmattedi/VMCSkills|ssh://git@github.com/vtmattedi/VMCSkills.git|ssh://git@github.com/vtmattedi/VMCSkills) ;;
  *) skip unexpected-remote ;;
esac
dirty="$(git status --porcelain --untracked-files=normal)" || skip status-failed
[[ -z "$dirty" ]] || skip dirty
head="$(git rev-parse HEAD)" || skip invalid-checkout
gitdir="$(git rev-parse --absolute-git-dir)"
state="$gitdir/vmcskills-bootstrap"
mkdir -p "$state"
# An atomic directory lock serializes bootstrap invocations. Never remove another process's lock.
mkdir "$state/lock" 2>/dev/null || skip busy
trap 'rmdir "$state/lock"' EXIT
cache="$state/$mode.cache"
pending="$state/install-pending"
now="$(date +%s)"
save() {
  local status="$1" revision="$2"
  printf '%s|%s|%s|%s|%s\n' "$(date +%s)" "$branch" "$remote" "$revision" "$status" > "$cache.tmp"
  mv -f "$cache.tmp" "$cache"
  report "$status"
}
# Revalidate after acquiring the lock; another invocation may have finished.
[[ "$(git symbolic-ref --quiet --short HEAD)" == "$branch" && "$(git rev-parse HEAD)" == "$head" ]] || skip checkout-changed
dirty="$(git status --porcelain --untracked-files=normal)" || skip status-failed
[[ -z "$dirty" ]] || skip dirty
if [[ "$mode" == auto && -f "$pending" ]]; then
  if ! bash "$repo/scripts/install.sh" >&2; then skip install-failed; fi
  rm -f "$pending" "$cache"
fi
if [[ "$force" == 0 && -f "$cache" ]]; then
  IFS='|' read -r stamp oldbranch oldremote oldhead oldstatus < "$cache" || true
  if [[ "${stamp:-}" =~ ^[0-9]{1,12}$ && "$oldbranch" == "$branch" && "$oldremote" == "$remote" && "$oldhead" == "$head" ]]; then
    age=$((now - 10#$stamp))
    if (( age >= 0 && age < 900 )); then
      report "cached-$oldstatus"
      exit 0
    fi
  fi
fi
# Fetch exactly the selected channel into a private ref; never merge FETCH_HEAD.
export GIT_TERMINAL_PROMPT=0
ref="refs/vmcskills/bootstrap/$branch"
if ! git fetch --no-tags --no-recurse-submodules origin "+refs/heads/$branch:$ref" >&2; then
  save offline "$head"; exit 0
fi
tip="$(git rev-parse --verify "$ref^{commit}")" || skip fetch-failed
if [[ "$head" == "$tip" ]]; then save current "$head"; exit 0; fi
if git merge-base --is-ancestor "$tip" "$head"; then
  save ahead "$head"; exit 0
else
  [[ $? == 1 ]] || skip ancestry-failed
fi
if git merge-base --is-ancestor "$head" "$tip"; then
  :
else
  [[ $? == 1 ]] || skip ancestry-failed
  save diverged "$head"; exit 0
fi
if [[ "$mode" == check ]]; then save available "$head"; exit 0; fi
# Do not update a checkout that changed during the fetch.
[[ "$(git symbolic-ref --quiet --short HEAD)" == "$branch" && "$(git rev-parse HEAD)" == "$head" && "$(git remote get-url origin)" == "$remote" && "$(git rev-parse --symbolic-full-name '@{upstream}')" == "$upstream" ]] || skip checkout-changed
dirty="$(git status --porcelain --untracked-files=normal)" || skip status-failed
[[ -z "$dirty" ]] || skip dirty
touch "$pending"
if ! git merge --ff-only --no-autostash "$tip" >&2; then skip update-failed; fi
if ! bash "$repo/scripts/install.sh" >&2; then skip install-failed; fi
rm -f "$pending"
# Cache current, not updated: only the invocation that changed HEAD must reload.
save current "$(git rev-parse HEAD)" >/dev/null
report updated
