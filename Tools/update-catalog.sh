#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
build=$(mktemp -d)
trap 'rm -f "$build/render"; rmdir "$build"' EXIT
swiftc Sources/FormnilKit/*/*.swift Tools/RenderCatalog.swift Tools/ExportSensors.swift -o "$build/render"
"$build/render"
