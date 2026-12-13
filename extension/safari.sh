#!/bin/bash
# Wraps this extension as a Safari Web Extension (an Xcode project for macOS and iOS) in build/safari.
set -e; cd "$(dirname "$0")"
xcrun safari-web-extension-converter . --project-location ../build/safari --app-name "Bearing Focus" \
  --bundle-identifier com.tapariapurv.bearing.focus --swift --no-open --force
