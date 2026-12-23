#!/usr/bin/env bash
# Verify VexRock's checked-in mi50-arm gitlink and optional submodule checkout.
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
LOCK="$ROOT/userpatches/config/platform-core.lock"
MODULES="$ROOT/.gitmodules"

fail() {
  printf '[vexrock-core] ERROR: %s\n' "$*" >&2
  exit 1
}

[[ -f "$LOCK" ]] || fail "missing platform core lock: $LOCK"
[[ -f "$MODULES" ]] || fail "missing .gitmodules: $MODULES"
# shellcheck source=../userpatches/config/platform-core.lock
source "$LOCK"

[[ "$MI50_CORE_REPOSITORY_URL" == "https://github.com/HelaFaye/mi50-arm.git" ]] \
  || fail "unexpected mi50-arm repository URL: $MI50_CORE_REPOSITORY_URL"
[[ "$MI50_CORE_COMMIT" =~ ^[0-9a-f]{40}$ ]] \
  || fail "invalid immutable mi50-arm commit: $MI50_CORE_COMMIT"
[[ "$MI50_CORE_GITLINK_PATH" == "platform/mi50-arm" ]] \
  || fail "unexpected platform core path: $MI50_CORE_GITLINK_PATH"

module_path=$(git config --file "$MODULES" --get submodule.platform/mi50-arm.path) \
  || fail "missing submodule path configuration"
module_url=$(git config --file "$MODULES" --get submodule.platform/mi50-arm.url) \
  || fail "missing submodule URL configuration"
[[ "$module_path" == "$MI50_CORE_GITLINK_PATH" ]] \
  || fail ".gitmodules path '$module_path' does not match lock"
[[ "$module_url" == "$MI50_CORE_REPOSITORY_URL" ]] \
  || fail ".gitmodules URL '$module_url' does not match lock"

gitlink=$(git -C "$ROOT" ls-tree HEAD -- "$MI50_CORE_GITLINK_PATH")
[[ -n "$gitlink" ]] || fail "missing gitlink at $MI50_CORE_GITLINK_PATH"
read -r mode type sha path <<< "$gitlink"
[[ "$mode" == "160000" && "$type" == "commit" ]] \
  || fail "expected a gitlink (mode 160000, type commit), got: $gitlink"
[[ "$sha" == "$MI50_CORE_COMMIT" ]] \
  || fail "gitlink $sha does not match locked core commit $MI50_CORE_COMMIT"
[[ "$path" == "$MI50_CORE_GITLINK_PATH" ]] \
  || fail "gitlink path '$path' does not match lock '$MI50_CORE_GITLINK_PATH'"

checkout="$ROOT/$MI50_CORE_GITLINK_PATH"
[[ -d "$checkout" ]] || fail "submodule checkout missing; initialize submodules before building"
checkout_sha=$(git -C "$checkout" rev-parse HEAD) \
  || fail "cannot read checked-out mi50-arm revision"
[[ "$checkout_sha" == "$MI50_CORE_COMMIT" ]] \
  || fail "checked-out mi50-arm revision $checkout_sha does not match lock $MI50_CORE_COMMIT"

printf '[vexrock-core] PASS: %s pinned at %s\n' "$MI50_CORE_GITLINK_PATH" "$MI50_CORE_COMMIT"
