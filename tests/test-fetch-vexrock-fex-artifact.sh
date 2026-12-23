#!/usr/bin/env bash
# Offline tests for the FEX artifact fetcher's GitHub lookup and zip-digest gate.
# A fake curl serves the run and artifact listings; no network is used.
set -euo pipefail
ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
FETCH="$ROOT/scripts/fetch-vexrock-fex-artifact.sh"
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

# shellcheck source=userpatches/config/fex-source.lock
source "$ROOT/userpatches/config/fex-source.lock"

TMP=$(mktemp -d)
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/out"

# A zip that is not a valid FEX artifact: it passes the digest gate when the
# published digest matches, then must fail the exact member contract.
python3 - "$TMP/artifact.zip" <<'PY'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1], "w") as z:
    z.writestr("unexpected.txt", "not a FEX artifact\n")
PY
GOOD_SHA=$(sha256sum "$TMP/artifact.zip" | awk '{print $1}')

write_listings() {
  local digest=$1
  cat > "$TMP/runs.json" <<JSON
{"workflow_runs":[{"id":51031658709,"run_number":7,"head_sha":"$FEX_SOURCE_COMMIT","event":"push","head_branch":"main","path":"$FEX_WORKFLOW_PATH","status":"completed","conclusion":"success"}]}
JSON
  cat > "$TMP/artifacts.json" <<JSON
{"artifacts":[{"id":17537000955,"name":"$FEX_ARTIFACT_NAME","expired":false$digest}]}
JSON
}

cat > "$TMP/bin/curl" <<'CURL'
#!/usr/bin/env bash
out= url=
while (($#)); do
  case "$1" in
    --output) out=$2; shift 2 ;;
    -H|--retry|--retry-delay|--connect-timeout) shift 2 ;;
    -*) shift ;;
    *) url=$1; shift ;;
  esac
done
case "$url" in
  */actions/workflows/ccpp.yml/runs*) cp -- "$FAKE_DIR/runs.json" "$out" ;;
  */actions/runs/*/artifacts*) cp -- "$FAKE_DIR/artifacts.json" "$out" ;;
  */actions/artifacts/*/zip) cp -- "$FAKE_DIR/artifact.zip" "$out" ;;
  *) echo "unexpected URL: $url" >&2; exit 22 ;;
esac
CURL
chmod +x "$TMP/bin/curl"
export FAKE_DIR="$TMP" PATH="$TMP/bin:$PATH"
unset GH_TOKEN VEXROCK_FEX_ARTIFACT_ZIP

run_fetch() { { bash "$FETCH" --output-dir "$TMP/out" "$@" >/dev/null; } 2>&1; }

# 1. No token and no local zip: fail with guidance that names --artifact-zip.
write_listings ",\"digest\":\"sha256:$GOOD_SHA\""
out=$(run_fetch) && fail "fetch without a token or zip succeeded"
grep -q -- '--artifact-zip' <<<"$out" || fail "missing --artifact-zip guidance: $out"

# 2. Local zip whose SHA-256 differs from the published digest: rejected.
write_listings ",\"digest\":\"sha256:$(printf '0%.0s' {1..64})\""
out=$(run_fetch --artifact-zip "$TMP/artifact.zip") && fail "mismatched zip accepted"
grep -q "does not match GitHub's published digest" <<<"$out" || fail "wrong mismatch error: $out"

# 3. Local zip with no published digest: rejected (nothing to verify against).
write_listings ""
out=$(run_fetch --artifact-zip "$TMP/artifact.zip") && fail "zip accepted without a published digest"
grep -q "publishes no digest" <<<"$out" || fail "wrong no-digest error: $out"

# 4. Matching digest via the environment variable: passes the gate, then the
#    member contract rejects this non-FEX zip.
write_listings ",\"digest\":\"sha256:$GOOD_SHA\""
out=$(VEXROCK_FEX_ARTIFACT_ZIP="$TMP/artifact.zip" run_fetch) && fail "non-FEX zip accepted"
grep -q "members differ from the exact contract" <<<"$out" || fail "digest gate did not pass to member checks: $out"

# 5. A symlinked zip is refused.
ln -s "$TMP/artifact.zip" "$TMP/link.zip"
out=$(run_fetch --artifact-zip "$TMP/link.zip") && fail "symlinked zip accepted"
grep -q "regular, non-symlink" <<<"$out" || fail "wrong symlink error: $out"

# 6. Token download path also checks the published digest.
write_listings ",\"digest\":\"sha256:$(printf '1%.0s' {1..64})\""
out=$(GH_TOKEN=test-token run_fetch) && fail "token download with a mismatched digest accepted"
grep -q "does not match GitHub's published digest" <<<"$out" || fail "token path skipped the digest check: $out"

echo "PASS: FEX artifact lookup, local-zip digest gate and token-path digest check"
