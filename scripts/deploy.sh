#!/usr/bin/env bash
set -Eeuo pipefail

# Required deployment parameters
STORAGE_ACCOUNT="${1:?Storage account required}"
CONTAINER="${2:?Container name required}"
BUILD_ID="${3:?Build ID required}"
IDENTITY_CLIENT_ID="${4:?Managed identity client ID required}"

# Application directories
APP_ROOT="/var/www/skillspace"
RELEASES="$APP_ROOT/releases"
CURRENT="$APP_ROOT/current"
RELEASE_DIR="$RELEASES/$BUILD_ID"
TEMP_DIR=""
STAGING_DIR=""

PREVIOUS_RELEASE=""
SWITCHED=0

# Validate build ID
if [[ ! "$BUILD_ID" =~ ^[a-f0-9]{40}$ ]]; then
    echo "Invalid build ID"
    exit 1
fi

# Cleanup and rollback on failure
cleanup() {
    local status=$?
    trap - EXIT

    if [[ "$status" -ne 0 ]]; then
        echo "Deployment failed"

        if [[ "$SWITCHED" -eq 1 ]]; then
            if [[ -n "$PREVIOUS_RELEASE" ]]; then
                if ln -sfn "$PREVIOUS_RELEASE" "$APP_ROOT/.rollback" &&
                   mv -Tf "$APP_ROOT/.rollback" "$CURRENT"; then

                    if curl -fsS --max-time 10 http://127.0.0.1/health.json -o "$TEMP_DIR/rollback-health.json" &&
                       curl -fsS --max-time 10 http://127.0.0.1/version.json -o "$TEMP_DIR/rollback-version.json" &&
                       cmp "$PREVIOUS_RELEASE/health.json" "$TEMP_DIR/rollback-health.json" &&
                       cmp "$PREVIOUS_RELEASE/version.json" "$TEMP_DIR/rollback-version.json"; then
                        echo "ROLLBACK_SUCCESS"
                    else
                        echo "ROLLBACK_HEALTH_CHECK_FAILED"
                    fi
                else
                    echo "ROLLBACK_FAILED"
                fi
            else
                rm -f "$CURRENT"
                echo "No previous release available"
            fi
        fi
    fi

    if [[ -n "$TEMP_DIR" ]]; then
        rm -rf "$TEMP_DIR"
    fi
    if [[ -n "$STAGING_DIR" ]]; then
        rm -rf "$STAGING_DIR"
    fi
    exit "$status"
}

trap cleanup EXIT

TEMP_DIR="$(mktemp -d)"

mkdir -p "$RELEASES"

# Prevent concurrent deployments
exec 9>"$APP_ROOT/.deploy.lock"
flock -n 9 || {
    echo "Another deployment is running"
    exit 1
}

if [[ -L "$CURRENT" ]]; then
    PREVIOUS_RELEASE="$(readlink -f "$CURRENT")"
elif [[ -e "$CURRENT" ]]; then
    echo "Current path is not a symbolic link"
    exit 1
fi

# Authenticate using managed identity
echo "Authenticating with Azure Managed Identity"

az login --identity \
    --client-id "$IDENTITY_CLIENT_ID" \
    --allow-no-subscriptions \
    --output none

# Download application artifact
echo "Downloading application artifact"

for FILE in skillspace.zip skillspace.zip.sha256; do
    az storage blob download \
        --account-name "$STORAGE_ACCOUNT" \
        --container-name "$CONTAINER" \
        --name "$BUILD_ID/$FILE" \
        --file "$TEMP_DIR/$FILE" \
        --auth-mode login \
        --output none
done

# Verify artifact integrity
echo "Verifying SHA256 checksum"

(
    cd "$TEMP_DIR"
    sha256sum -c skillspace.zip.sha256
)

# Extract and validate application files
echo "Preparing release"

python3 - "$TEMP_DIR/skillspace.zip" "$TEMP_DIR/site" "$BUILD_ID" <<'PY'
import json
import sys
import zipfile
from pathlib import Path

archive, destination, build_id = sys.argv[1:]
required = {
    "index.html",
    "styles.css",
    "app.js",
    "workshops.js",
    "health.json",
    "version.json",
}

with zipfile.ZipFile(archive) as z:
    names = z.namelist()
    if len(names) != len(required) or set(names) != required:
        raise SystemExit("Unexpected artifact contents")
    z.extractall(destination)

root = Path(destination)

version = json.loads((root / "version.json").read_text())
health = json.loads((root / "health.json").read_text())

assert version["build"] == build_id, "Build mismatch"
assert health["status"] == "ok", "Health validation failed"
assert health["service"] == "skillspace", "Service mismatch"

print("Artifact validation passed")
PY

# Retain immutable release directories
if [[ -d "$RELEASE_DIR" ]]; then
    diff -qr "$TEMP_DIR/site" "$RELEASE_DIR"
else
    STAGING_DIR="$(mktemp -d "$RELEASES/.staging-XXXXXX")"
    cp -a "$TEMP_DIR/site/." "$STAGING_DIR/"
    chmod -R a+rX "$STAGING_DIR"
    mv -T "$STAGING_DIR" "$RELEASE_DIR"
    STAGING_DIR=""
fi

# Atomically activate the new release
echo "Activating release $BUILD_ID"

ln -sfn "$RELEASE_DIR" "$APP_ROOT/.next"
mv -Tf "$APP_ROOT/.next" "$CURRENT"
SWITCHED=1

# Smoke tests
echo "Running deployment smoke tests"

BASE_URL="http://127.0.0.1"

for FILE in index.html styles.css app.js workshops.js health.json version.json; do
    curl --fail --silent --show-error \
        --max-time 10 \
        "$BASE_URL/$FILE" \
        -o "$TEMP_DIR/smoke-$FILE"

    cmp "$RELEASE_DIR/$FILE" "$TEMP_DIR/smoke-$FILE"
done

python3 - "$TEMP_DIR" "$BUILD_ID" <<'PY'
import json
import sys
from pathlib import Path

root = Path(sys.argv[1])
expected = sys.argv[2]

health = json.loads((root / "smoke-health.json").read_text())
version = json.loads((root / "smoke-version.json").read_text())

assert health["status"] == "ok"
assert health["service"] == "skillspace"
assert version["build"] == expected

print("Smoke tests passed")
PY

echo "DEPLOYMENT_SUCCESS build=$BUILD_ID"
