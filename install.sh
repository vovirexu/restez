#!/bin/sh
# restez installer. One command, no developer tools.
#
#   curl -fsSL https://raw.githubusercontent.com/vovirexu/restez/main/install.sh | sh
#
# Downloads the latest release, puts restez.app in Applications and opens it.
# Run the same line to update.

set -eu

REPO="vovirexu/restez"
APP="restez"
ZIP_URL="${RESTEZ_URL:-https://github.com/$REPO/releases/latest/download/restez.zip}"

say() { printf '%s\n' "$*"; }
fail() { printf 'restez: %s\n' "$*" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || fail "this installer is for macOS"

version=$(sw_vers -productVersion)
major=${version%%.*}
if ! [ "$major" -ge 26 ] 2>/dev/null; then
  fail "restez needs macOS 26 or later. This Mac runs $version."
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

say "Downloading restez..."
curl -fsSL "$ZIP_URL" -o "$tmp/restez.zip" ||
  fail "download failed. Is the release published yet? https://github.com/$REPO/releases"

ditto -x -k "$tmp/restez.zip" "$tmp" || fail "the download looks broken"
[ -d "$tmp/$APP.app" ] || fail "the download does not contain $APP.app"

if [ -w /Applications ]; then
  target="/Applications"
else
  mkdir -p "$HOME/Applications"
  target="$HOME/Applications"
fi

say "Installing into $target..."
pkill -x "$APP" 2>/dev/null || true
rm -rf "$target/$APP.app"
cp -R "$tmp/$APP.app" "$target/$APP.app"

# curl never quarantines, but a zip that came from a browser or another Mac
# can carry the flag. Clear it so the app opens on the first try.
xattr -dr com.apple.quarantine "$target/$APP.app" 2>/dev/null || true

open "$target/$APP.app"
say "Done. restez is in the menu bar. Click the eye for settings."
