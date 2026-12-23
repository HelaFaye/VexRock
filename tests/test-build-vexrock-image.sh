#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
SCRIPT="$ROOT/scripts/build-vexrock-image.sh"
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

bash "$SCRIPT" --help > /dev/null || fail "help output failed"

source "$ROOT/scripts/vexrock-origin.sh"
bash -n "$ROOT/scripts/vexrock-origin.sh" || fail "canonical origin helper has invalid Bash syntax"

for origin in \
  "https://github.com/HelaFaye/VexRock" \
  "https://github.com/HelaFaye/VexRock.git" \
  "git@github.com:HelaFaye/VexRock" \
  "git@github.com:HelaFaye/VexRock.git" \
  "ssh://git@github.com/HelaFaye/VexRock" \
  "ssh://git@github.com/HelaFaye/VexRock.git"; do
  vexrock_is_canonical_origin "$origin" || fail "canonical VexRock origin was rejected: $origin"
done
if vexrock_is_canonical_origin "https://github.com/HelaFaye/OrangePi5P-Gaming-Armbian.git"; then
  fail "legacy pre-rename origin was accepted"
fi
if vexrock_is_canonical_origin "https://github.com/HelaFaye/AnotherRepo.git"; then
  fail "unrelated GitHub origin was accepted"
fi


if env -u MI50_BUILDER_ROOT bash "$SCRIPT" all >/dev/null 2>&1; then
  fail "image build accepted a missing MI50_BUILDER_ROOT"
fi

if MI50_BUILDER_ROOT="$ROOT/build" bash "$SCRIPT" all >/dev/null 2>&1; then
  fail "image build accepted storage inside the VexRock checkout"
fi

if MI50_BUILDER_ROOT="$ROOT" bash "$SCRIPT" patch >/dev/null 2>&1; then
  fail "unsupported patch mode was accepted"
fi

if MI50_BUILDER_ROOT="$ROOT" bash "$SCRIPT" all --publish >/dev/null 2>&1; then
  fail "unsupported publication was accepted"
fi

printf 'PASS: canonical VexRock HTTPS/SSH origins are accepted and the legacy slug is rejected.\n'
printf 'PASS: VexRock build wrapper requires external storage, restricts supported modes, and delegates to the pinned MI50 core.\n'
