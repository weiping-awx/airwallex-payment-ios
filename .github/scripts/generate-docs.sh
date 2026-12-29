#!/bin/bash

# Documentation generation script for Airwallex iOS SDK using Swift Package Manager

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Accept VERSION as command line argument or environment variable
if [ $# -eq 1 ]; then
    VERSION="$1"
elif [ -n "${VERSION:-}" ]; then
    VERSION="${VERSION}"
else
    # Read version from Airwallex/Airwallex.xcconfig
    XCCONFIG_PATH="Airwallex/Airwallex.xcconfig"
    if [ -f "$XCCONFIG_PATH" ]; then
        VERSION=$(grep -E '^[[:space:]]*AIRWALLEX_VERSION[[:space:]]*=' "$XCCONFIG_PATH" | sed -E 's/^[^=]*=[[:space:]]*//; s/[[:space:]]*$//')
        if [ -z "$VERSION" ]; then
            echo "✗ Error: Could not extract AIRWALLEX_VERSION from $XCCONFIG_PATH"
            exit 1
        fi
        echo "Using version from $XCCONFIG_PATH: $VERSION"
    else
        echo "Usage: $0 <version> or set VERSION environment variable"
        echo "Example: $0 1.0.0 or VERSION=1.0.0 $0"
        echo "Alternatively, ensure $XCCONFIG_PATH exists"
        exit 1
    fi
fi

echo "Building documentation for version: $VERSION"

docc_supports_markdown_output() {
    xcrun docc convert --help 2>&1 | grep -q "enable-experimental-markdown-output"
}

DOCC_FLAGS=()
if [ "${REQUIRE_MARKDOWN_DOCS:-}" = "true" ]; then
    if docc_supports_markdown_output; then
        DOCC_FLAGS=(--enable-experimental-markdown-output --enable-experimental-markdown-output-manifest)
    else
        echo "✗ Error: DocC markdown output is not available in this Xcode version"
        echo "  Requires Xcode 26.4+ (see: xcrun docc convert --help | grep markdown)"
        echo "  For CI, use runs-on: macos-26 and xcode-version: '26.4' or newer in deploy-md-docs.yml"
        exit 1
    fi
fi

# Prepare
rm -rf DerivedData/*
rm -rf docs/*
rm -rf md-docs
mkdir -p docs

# Build symbol graphs for Airwallex and its @_exported sub-modules
xcodebuild docbuild \
    -workspace Airwallex.xcworkspace \
    -scheme Airwallex \
    -destination "generic/platform=iOS" \
    -derivedDataPath DerivedData \
    -skipPackagePluginValidation \
    -configuration Release

# Restore doc comments stripped by Swift's -emit-symbol-graph on @_exported imports
ENRICHED_SYMBOL_GRAPHS="DerivedData/EnrichedSymbolGraphs"
rm -rf "$ENRICHED_SYMBOL_GRAPHS"
"$SCRIPT_DIR/enrich-symbol-graphs.swift" "DerivedData/Build/Intermediates.noindex" "$ENRICHED_SYMBOL_GRAPHS"

# Build the unified Airwallex.doccarchive from the enriched symbol graph
"$(xcrun --find docc)" convert Airwallex/Airwallex/Airwallex.docc \
    --additional-symbol-graph-dir "$ENRICHED_SYMBOL_GRAPHS" \
    --fallback-display-name Airwallex \
    --fallback-bundle-identifier com.airwallex.Airwallex \
    --fallback-default-module-kind Framework \
    --output-path docs/Airwallex.doccarchive \
    --no-transform-for-static-hosting \
    ${DOCC_FLAGS[@]+"${DOCC_FLAGS[@]}"}

# Transform for static hosting
"$(xcrun --find docc)" process-archive \
    transform-for-static-hosting docs/Airwallex.doccarchive \
    --output-path ./docs/html/ \
    --hosting-base-path "/airwallex-payment-ios/$VERSION"

# Create redirect index.html under docs/
mkdir -p docs/redirect

cat > docs/redirect/index.html << EOF
<head>
  <meta http-equiv="Refresh" content="0; url='/airwallex-payment-ios/$VERSION/documentation/airwallex'" />
</head>
EOF

if [ ${#DOCC_FLAGS[@]} -gt 0 ]; then
    "$SCRIPT_DIR/extract-markdown-from-doccarchive.sh" docs/Airwallex.doccarchive md-docs
elif [ "${REQUIRE_MARKDOWN_DOCS:-}" = "true" ]; then
    echo "✗ Error: Markdown output is required but DocC markdown flags are not available"
    exit 1
fi

if [ "${REQUIRE_MARKDOWN_DOCS:-}" = "true" ]; then
    if [ -z "$(find md-docs -name '*.md' -print -quit 2>/dev/null)" ]; then
        echo "✗ Error: REQUIRE_MARKDOWN_DOCS is set but no .md files were produced in md-docs/"
        exit 1
    fi
fi

echo "Documentation generated in ./docs/html"
echo "Redirect index.html created in ./docs/redirect/"
