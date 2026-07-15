#!/usr/bin/env bash
set -euo pipefail

echo "==> Aidoku SCUI bootstrap"
echo "Swift: $(swift --version 2>&1 | head -1)"

echo "==> Sync Package.swift SCUI markers with Sources/"
swift Scripts/merge-scui-package.swift --write
swift Scripts/merge-scui-package.swift --check

echo "==> Resolve packages"
swift package resolve

echo "==> Build AidokuDomain"
swift build --target AidokuDomain

echo "==> Test AidokuDomain"
swift test --filter AidokuDomainTests

echo "==> Build AidokuSCUIApp (requires SwiftCrossUI / platform backend)"
swift build --product AidokuSCUIApp || {
  echo "AidokuSCUIApp build failed — check GTK/WinUI system deps if on Linux/Windows"
  exit 1
}

echo "Done. See Docs/PackageLayout.md and Docs/IntegrationChecklist.md"
