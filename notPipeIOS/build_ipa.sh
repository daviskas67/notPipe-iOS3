#!/bin/sh
set -eu
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
cd "$ROOT"
: "${THEOS:=$HOME/theos}"
export THEOS
if [ ! -d "$THEOS" ]; then echo "ERROR: Theos missing at $THEOS" >&2; exit 1; fi
if [ ! -d "$THEOS/sdks/iPhoneOS3.1.3.sdk" ]; then echo "ERROR: iPhoneOS3.1.3.sdk missing" >&2; exit 1; fi
command -v zip >/dev/null 2>&1 || { echo "ERROR: zip missing" >&2; exit 1; }
command -v unzip >/dev/null 2>&1 || { echo "ERROR: unzip missing" >&2; exit 1; }
make clean
make package FINALPACKAGE=1
IPA_FILE="$(find packages -maxdepth 1 -type f -name '*.ipa' -print | sort | tail -n 1)"
[ -n "$IPA_FILE" ] || { echo "ERROR: no IPA generated" >&2; exit 1; }
OUT="$ROOT/notPipe.ipa"
cp "$IPA_FILE" "$OUT"
unzip -t "$OUT" >/dev/null
CHECK_DIR="$(mktemp -d)"
trap 'rm -rf "$CHECK_DIR"' EXIT
unzip -q "$OUT" -d "$CHECK_DIR"
APP="$CHECK_DIR/Payload/notPipe.app"
BIN="$APP/notPipe"
[ -d "$APP" ] || { echo "ERROR: Payload/notPipe.app missing" >&2; exit 1; }
[ -f "$BIN" ] || { echo "ERROR: notPipe executable missing" >&2; exit 1; }
[ -f "$APP/Info.plist" ] || { echo "ERROR: Info.plist missing" >&2; exit 1; }
if command -v lipo >/dev/null 2>&1; then
    lipo -info "$BIN"
    lipo "$BIN" -verify_arch armv6 armv7
fi
if command -v plutil >/dev/null 2>&1; then
    MINIMUM_OS="$(plutil -extract MinimumOSVersion raw -o - "$APP/Info.plist")"
    echo "Minimum iOS version: $MINIMUM_OS"
    [ "$MINIMUM_OS" = "3.0" ] || { echo "ERROR: MinimumOSVersion is not 3.0" >&2; exit 1; }
fi
echo "Created and validated: $OUT"
