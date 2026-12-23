#!/usr/bin/env bash
# Fetch the successful, exact-commit ARMv8.0 install artifact from HelaFaye/FEX.
# No PPA, moving release tag, or unaudited binary fallback is permitted.
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
LOCK="$ROOT/userpatches/config/fex-source.lock"
fail() { printf '[vexrock-fex-fetch] ERROR: %s\n' "$*" >&2; exit 1; }
log() { printf '[vexrock-fex-fetch] %s\n' "$*" >&2; }

[[ -f "$LOCK" && ! -L "$LOCK" ]] || fail "FEX source lock is missing or unsafe: $LOCK"
# shellcheck source=userpatches/config/fex-source.lock
source "$LOCK"

[[ "$FEX_REPOSITORY" == HelaFaye/FEX ]] || fail "unexpected FEX repository in lock."
[[ "$FEX_REPOSITORY_URL" == https://github.com/HelaFaye/FEX.git ]] || fail "unexpected FEX source URL in lock."
[[ "$FEX_SOURCE_COMMIT" =~ ^[0-9a-f]{40}$ ]] || fail "FEX source commit must be a full immutable SHA."
[[ "$FEX_WORKFLOW_PATH" == .github/workflows/ccpp.yml ]] || fail "unexpected FEX build workflow in lock."
[[ "$FEX_ARTIFACT_NAME" == "fex-arm64-armv8.0-$FEX_SOURCE_COMMIT" ]] || fail "FEX artifact name must be derived from the locked source commit."
[[ "$FEX_ARCHIVE_NAME" == fex-install-arm64-armv8.0.tar.gz ]] || fail "unexpected FEX install archive name."
[[ "$FEX_MANIFEST_NAME" == fex-build-manifest.json ]] || fail "unexpected FEX manifest name."

OUTPUT_DIR=${VEXROCK_FEX_ARTIFACT_DIR:-}
ZIP_INPUT=${VEXROCK_FEX_ARTIFACT_ZIP:-}
while (($#)); do
  case "$1" in
    --output-dir)
      (($# >= 2)) || fail "--output-dir requires a path."
      OUTPUT_DIR=$2
      shift 2
      ;;
    --artifact-zip)
      (($# >= 2)) || fail "--artifact-zip requires a path."
      ZIP_INPUT=$2
      shift 2
      ;;
    -h|--help)
      cat <<'USAGE'
Usage: scripts/fetch-vexrock-fex-artifact.sh [--output-dir PATH] [--artifact-zip PATH]

Find the successful Actions run for the exact SHA in
userpatches/config/fex-source.lock (a pull_request run, or a push run on the
fork's main branch), download its ARMv8.0 artifact, verify
its archive checksum and embedded source/submodule manifest, and print the
validated archive path. Run and artifact lookup work anonymously; GitHub
requires an authenticated token (GH_TOKEN) to download any Actions
artifact zip, including from a public repository.

Without a token, download the artifact zip from the run page in a signed-in
browser and pass it with --artifact-zip PATH (or VEXROCK_FEX_ARTIFACT_ZIP).
Its SHA-256 must equal the digest GitHub publishes for that artifact; the
same archive, checksum and manifest checks then apply.
USAGE
      exit 0
      ;;
    *) fail "unknown argument: $1" ;;
  esac
done

[[ -n "$OUTPUT_DIR" ]] || fail "set VEXROCK_FEX_ARTIFACT_DIR or pass --output-dir."
mkdir -p -- "$OUTPUT_DIR"
OUTPUT_DIR=$(cd -- "$OUTPUT_DIR" && pwd -P)
[[ "$OUTPUT_DIR" != "$ROOT" && "$OUTPUT_DIR" != "$ROOT"/* ]] \
  || fail "FEX build artifacts must be stored outside the VexRock checkout."

for command_name in curl python3 sha256sum; do
  command -v "$command_name" >/dev/null 2>&1 || fail "missing required host tool: $command_name"
done

TMP=$(mktemp -d "${TMPDIR:-/tmp}/vexrock-fex.XXXXXXXX")
cleanup() { rm -rf -- "$TMP"; }
trap cleanup EXIT

curl_api() {
  local url=$1 output=$2
  local -a headers=(
    -H 'Accept: application/vnd.github+json'
    -H 'X-GitHub-Api-Version: 2022-11-28'
  )
  if [[ -n "${GH_TOKEN:-}" ]]; then
    headers+=(-H "Authorization: Bearer $GH_TOKEN")
  fi
  curl --fail --silent --show-error --location --retry 3 --retry-delay 2 \
    --connect-timeout 30 "${headers[@]}" --output "$output" "$url" \
    || fail "GitHub API request failed: $url"
}

API="https://api.github.com/repos/$FEX_REPOSITORY"
RUNS_JSON="$TMP/runs.json"
curl_api "$API/actions/workflows/ccpp.yml/runs?head_sha=$FEX_SOURCE_COMMIT&per_page=100" "$RUNS_JSON"

RUN_ID=$(python3 - "$RUNS_JSON" "$FEX_SOURCE_COMMIT" "$FEX_WORKFLOW_PATH" <<'PY'
import json
import sys

path, expected_sha, expected_workflow = sys.argv[1:]
with open(path, "r", encoding="utf-8") as handle:
    document = json.load(handle)
runs = [
    run for run in document.get("workflow_runs", [])
    if run.get("head_sha") == expected_sha
    # A pull_request run for the locked SHA, or a push run on the fork's main
    # branch (only maintainers can push there). Runs from other events or
    # other pushed branches are not accepted.
    and (run.get("event") == "pull_request"
         or (run.get("event") == "push" and run.get("head_branch") == "main"))
    and run.get("path") == expected_workflow
    and run.get("status") == "completed"
    and run.get("conclusion") == "success"
]
runs.sort(key=lambda item: (item.get("run_number", 0), item.get("id", 0)), reverse=True)
if not runs:
    raise SystemExit("No completed successful FEX build workflow (pull_request, or push on main) exists for the locked source SHA.")
print(runs[0]["id"])
PY
) || fail "no successful FEX build run found for $FEX_SOURCE_COMMIT; refusing a PPA or other-source fallback."
[[ "$RUN_ID" =~ ^[0-9]+$ ]] || fail "GitHub returned an invalid FEX workflow run ID."

ARTIFACTS_JSON="$TMP/artifacts.json"
curl_api "$API/actions/runs/$RUN_ID/artifacts?per_page=100" "$ARTIFACTS_JSON"
ARTIFACT_ID=$(python3 - "$ARTIFACTS_JSON" "$FEX_ARTIFACT_NAME" <<'PY'
import json
import sys

path, expected_name = sys.argv[1:]
with open(path, "r", encoding="utf-8") as handle:
    document = json.load(handle)
items = [
    item for item in document.get("artifacts", [])
    if item.get("name") == expected_name and not item.get("expired", True)
]
if len(items) != 1:
    raise SystemExit(
        f"Expected exactly one unexpired artifact named {expected_name!r}; found {len(items)}."
    )
print(items[0]["id"], items[0].get("digest") or "")
PY
) || fail "the successful FEX run does not expose exactly one unexpired ARMv8.0 artifact."
read -r ARTIFACT_ID ARTIFACT_DIGEST <<<"$ARTIFACT_ID"
[[ "$ARTIFACT_ID" =~ ^[0-9]+$ ]] || fail "GitHub returned an invalid FEX artifact ID."
ARTIFACT_ZIP_SHA=
if [[ "${ARTIFACT_DIGEST:-}" =~ ^sha256:([0-9a-f]{64})$ ]]; then
  ARTIFACT_ZIP_SHA=${BASH_REMATCH[1]}
elif [[ -n "${ARTIFACT_DIGEST:-}" ]]; then
  fail "GitHub returned an unexpected artifact digest format: $ARTIFACT_DIGEST"
fi

ZIP="$TMP/fex-artifact.zip"
if [[ -n "$ZIP_INPUT" ]]; then
  [[ -f "$ZIP_INPUT" && ! -L "$ZIP_INPUT" ]] || fail "--artifact-zip must name a regular, non-symlink file: $ZIP_INPUT"
  [[ -n "$ARTIFACT_ZIP_SHA" ]] \
    || fail "GitHub publishes no digest for artifact $ARTIFACT_ID, so a locally supplied zip cannot be verified; use GH_TOKEN instead."
  cp -- "$ZIP_INPUT" "$ZIP"
  log "Using the locally supplied artifact zip for $FEX_ARTIFACT_NAME (run $RUN_ID, artifact $ARTIFACT_ID)."
else
  log "Downloading $FEX_ARTIFACT_NAME from successful FEX workflow run $RUN_ID."
  [[ -n "${GH_TOKEN:-}" ]] \
    || fail "GH_TOKEN is required: GitHub only serves Actions artifact zips to authenticated requests. Without a token, download the zip from https://github.com/$FEX_REPOSITORY/actions/runs/$RUN_ID in a signed-in browser and pass --artifact-zip PATH (or VEXROCK_FEX_ARTIFACT_ZIP=PATH)."
  # curl does not forward this Authorization header when GitHub redirects the
  # download to its pre-signed blob-storage URL on another host.
  curl --fail --silent --show-error --location --retry 3 --retry-delay 2 \
    --connect-timeout 30 -H "Authorization: Bearer $GH_TOKEN" \
    "$API/actions/artifacts/$ARTIFACT_ID/zip" --output "$ZIP" \
    || fail "could not download the public FEX Actions artifact $ARTIFACT_ID."
fi
if [[ -n "$ARTIFACT_ZIP_SHA" ]]; then
  ZIP_SHA=$(sha256sum -- "$ZIP" | awk '{print $1}')
  [[ "$ZIP_SHA" == "$ARTIFACT_ZIP_SHA" ]] \
    || fail "artifact zip SHA-256 $ZIP_SHA does not match GitHub's published digest $ARTIFACT_ZIP_SHA."
fi

EXTRACT="$TMP/extracted"
mkdir -m 0700 "$EXTRACT"
python3 - "$ZIP" "$EXTRACT" "$FEX_ARCHIVE_NAME" "$FEX_MANIFEST_NAME" <<'PY'
import sys
import zipfile
from pathlib import PurePosixPath

zip_path, output, archive_name, manifest_name = sys.argv[1:]
expected = {archive_name, archive_name + ".sha256", manifest_name}
with zipfile.ZipFile(zip_path) as archive:
    entries = [entry for entry in archive.infolist() if not entry.is_dir()]
    names = set()
    for entry in entries:
        path = PurePosixPath(entry.filename)
        if path.is_absolute() or ".." in path.parts or len(path.parts) != 1:
            raise SystemExit(f"Unsafe or unexpected artifact ZIP path: {entry.filename}")
        names.add(entry.filename)
    if names != expected or len(entries) != len(expected):
        raise SystemExit(
            f"FEX artifact members differ from the exact contract; "
            f"expected={sorted(expected)!r}, found={sorted(names)!r}"
        )
    for entry in entries:
        destination = output + "/" + entry.filename
        with archive.open(entry) as source, open(destination, "xb") as target:
            target.write(source.read())
PY

ARCHIVE="$EXTRACT/$FEX_ARCHIVE_NAME"
SIDECAR="$EXTRACT/$FEX_ARCHIVE_NAME.sha256"
MANIFEST="$EXTRACT/$FEX_MANIFEST_NAME"
[[ -s "$ARCHIVE" && -s "$SIDECAR" && -s "$MANIFEST" ]] || fail "FEX artifact download is incomplete."

VERIFIED_SHA=$(python3 - "$ARCHIVE" "$SIDECAR" "$MANIFEST" "$FEX_SOURCE_COMMIT" "$FEX_REPOSITORY" <<'PY'
import hashlib
import json
import sys
import tarfile
from pathlib import PurePosixPath

archive_path, sidecar_path, external_manifest_path, expected_sha, repository = sys.argv[1:]
with open(archive_path, "rb") as handle:
    archive_digest = hashlib.sha256(handle.read()).hexdigest()
with open(sidecar_path, "r", encoding="ascii") as handle:
    sidecar = handle.read().strip().split()
if len(sidecar) < 2 or sidecar[0].lower() != archive_digest or PurePosixPath(sidecar[-1]).name != PurePosixPath(archive_path).name:
    raise SystemExit("FEX archive SHA-256 does not match the published checksum sidecar.")

with open(external_manifest_path, "r", encoding="utf-8") as handle:
    external = json.load(handle)
expected = {
    "schema": "vexrock-fex-install-v1",
    "repository": repository,
    "source_commit": expected_sha,
    "architecture": "arm64",
    "cpu_baseline": "armv8.0-a+crc",
    "cmake_tune_arch": "generic",
    "cmake_tune_cpu": "none",
    "install_prefix": "/usr",
    "build_thunks": True,
    "binfmt_registration": False,
    "experimental_memory_access_telemetry": "default-off; not enabled by this build",
}
for key, value in expected.items():
    if external.get(key) != value:
        raise SystemExit(f"FEX build manifest mismatch for {key}: {external.get(key)!r} != {value!r}")
submodules = external.get("submodules")
if not isinstance(submodules, list):
    raise SystemExit("FEX build manifest has no recursive submodule revision list.")
for item in submodules:
    if not isinstance(item, dict) or not isinstance(item.get("path"), str) or not item.get("path") or not isinstance(item.get("commit"), str) or len(item["commit"]) != 40:
        raise SystemExit(f"Invalid FEX submodule provenance entry: {item!r}")
    if any(ch not in "0123456789abcdef" for ch in item["commit"]):
        raise SystemExit(f"Invalid FEX submodule commit: {item!r}")

license_files = external.get("license_files")
if not isinstance(license_files, list) or not license_files:
    raise SystemExit("FEX build manifest has no bundled license and notice inventory.")
license_paths = set()
for item in license_files:
    if not isinstance(item, dict):
        raise SystemExit(f"Invalid FEX license inventory entry: {item!r}")
    path = item.get("path")
    digest = item.get("sha256")
    if not isinstance(path, str) or not path.startswith("usr/share/doc/vexrock-fex/licenses/"):
        raise SystemExit(f"FEX license path is outside its notice directory: {item!r}")
    if path in license_paths or not isinstance(digest, str) or len(digest) != 64 or any(char not in "0123456789abcdef" for char in digest):
        raise SystemExit(f"Invalid or duplicate FEX license inventory entry: {item!r}")
    license_paths.add(path)

required = {
    "usr/bin/FEX",
    "usr/bin/FEXBash",
    "usr/bin/FEXServer",
    "usr/bin/FEXRootFSFetcher",
    "usr/share/fex-emu",
    "usr/lib/fex-emu/HostThunks",
    "usr/share/fex-emu/GuestThunks",
    "usr/share/doc/vexrock-fex/licenses",
    "usr/share/vexrock/fex-build-manifest.json",
}
seen = set()
with tarfile.open(archive_path, "r:gz") as archive:
    members = archive.getmembers()
    if not members:
        raise SystemExit("FEX install archive is empty.")
    for member in members:
        path = PurePosixPath(member.name)
        if member.name == "usr":
            if not member.isdir():
                raise SystemExit("FEX install archive root 'usr' must be a directory.")
            continue
        if path.is_absolute() or ".." in path.parts or not member.name.startswith("usr/"):
            raise SystemExit(f"Unsafe FEX install archive path: {member.name}")
        if not (member.isdir() or member.isfile() or member.issym() or member.islnk()):
            raise SystemExit(f"Unsupported special file in FEX install archive: {member.name}")
        if member.issym():
            target = PurePosixPath(member.linkname)
            resolved = target if target.is_absolute() else path.parent.joinpath(target)
            parts = []
            for part in resolved.parts:
                if part in ("", "/", "."):
                    continue
                if part == "..":
                    if not parts:
                        raise SystemExit(f"FEX symlink escapes /usr: {member.name} -> {member.linkname}")
                    parts.pop()
                else:
                    parts.append(part)
            if not parts or parts[0] != "usr":
                raise SystemExit(f"FEX symlink escapes /usr: {member.name} -> {member.linkname}")
        if member.islnk():
            target = PurePosixPath(member.linkname)
            if target.is_absolute() or ".." in target.parts or not member.linkname.startswith("usr/"):
                raise SystemExit(f"Unsafe FEX hardlink: {member.name} -> {member.linkname}")
        seen.add(member.name)
    missing = sorted(required - seen)
    if missing:
        raise SystemExit(f"FEX install archive is missing required paths: {missing!r}")
    embedded = archive.extractfile("usr/share/vexrock/fex-build-manifest.json")
    if embedded is None:
        raise SystemExit("FEX install archive has no embedded build manifest.")
    member_by_name = {member.name: member for member in members}
    for item in license_files:
        member = member_by_name.get(item["path"])
        if member is None or not member.isfile():
            raise SystemExit(f"FEX license text is missing from the install archive: {item['path']}")
        source = archive.extractfile(member)
        if source is None:
            raise SystemExit(f"Could not read FEX license text: {item['path']}")
        license_digest = hashlib.sha256(source.read()).hexdigest()
        if license_digest != item["sha256"]:
            raise SystemExit(f"FEX license text hash mismatch: {item['path']}")
    embedded_manifest = json.load(embedded)
if embedded_manifest != external:
    raise SystemExit("External FEX build manifest differs from the manifest embedded in the install archive.")
# Print the archive digest (not a license digest from the loops above).
print(archive_digest)
PY
) || fail "the FEX artifact archive, checksum sidecar or build manifest failed verification."

ACTUAL_SHA=$(sha256sum "$ARCHIVE" | awk '{print $1}')
[[ "$VERIFIED_SHA" == "$ACTUAL_SHA" ]] || fail "verified FEX archive digest does not match the archive on disk."
DEST="$OUTPUT_DIR/$FEX_ARCHIVE_NAME"
if [[ -e "$DEST" || -L "$DEST" ]]; then
  [[ -f "$DEST" && ! -L "$DEST" ]] || fail "existing artifact destination is not a regular file: $DEST"
  EXISTING_SHA=$(sha256sum "$DEST" | awk '{print $1}')
  [[ "$EXISTING_SHA" == "$ACTUAL_SHA" ]] || fail "refusing to overwrite a different FEX artifact already present at $DEST."
else
  DEST_TMP="$DEST.tmp.$$"
  cp -- "$ARCHIVE" "$DEST_TMP"
  chmod 0644 "$DEST_TMP"
  [[ "$(sha256sum "$DEST_TMP" | awk '{print $1}')" == "$ACTUAL_SHA" ]] || fail "FEX artifact changed while copying to the cache."
  mv -- "$DEST_TMP" "$DEST"
fi
log "Verified HelaFaye/FEX @ $FEX_SOURCE_COMMIT (run $RUN_ID, artifact $ARTIFACT_ID, SHA-256 $ACTUAL_SHA)."
printf '%s\n' "$DEST"
