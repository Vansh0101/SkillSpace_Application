
#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")/.."

PROJECT_DIR="$(pwd)"
BUILD_ID="${GITHUB_SHA:-$(git rev-parse HEAD)}"
BUILD_DIR="$(mktemp -d)"

trap 'rm -rf "$BUILD_DIR"' EXIT

mkdir -p dist
cp -a site/. "$BUILD_DIR/"

python3 - "$BUILD_DIR/version.json" "$BUILD_ID" <<'PY'
import json
import sys

path = sys.argv[1]
build_id = sys.argv[2]

with open(path) as f:
    data = json.load(f)

data["build"] = build_id

with open(path, "w") as f:
    json.dump(data, f, indent=2)
    f.write("\n")

print("Version:", data["version"])
print("Build:", data["build"])
PY

rm -f dist/skillspace.zip dist/skillspace.zip.sha256

(
    cd "$BUILD_DIR"
    export TZ=UTC
    find . -type f -exec touch -t 202001010000 {} +
    zip -X -q "$PROJECT_DIR/dist/skillspace.zip" \
        app.js health.json index.html styles.css version.json workshops.js
)

(
    cd dist
    sha256sum skillspace.zip > skillspace.zip.sha256
    sha256sum -c skillspace.zip.sha256
)

echo "Build completed successfully"
ls -lh dist/
