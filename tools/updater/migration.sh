#!/bin/bash
# Migration releases have a separate fixed feed and are never full installers.
set -euo pipefail
cd "$(dirname "$0")"
out="$(cd "$1" && pwd)"
work="$(mktemp -d "$out/helper-XXXXXX")"
trap 'rm -rf "$work"' EXIT
GOOS=windows GOARCH=amd64 CGO_ENABLED=0 go build -trimpath -buildvcs=false -ldflags="-s -w -H windowsgui -X main.entry=migration" -o "$work/windows.exe" .
for arch in arm64 amd64; do
  GOOS=darwin GOARCH=$arch CGO_ENABLED=1 go build -trimpath -buildvcs=false -ldflags="-s -w -X main.entry=migration" -o "$work/$arch" .
done
python3 bridge.py "$out" "$work" >/dev/null
(cd "$out" && shasum -a 256 majo-macos.zip majo-windows.zip >SHA256SUMS)
