#!/bin/sh
# Renders the README shots from docs/shots.html.
#
# Uses the Chromium that Playwright installs, or any Chrome on the Mac.
# Point CHROME at another build if you have one.
#
#   ./docs/export.sh
#
# Writes docs/break.jpg, docs/done.jpg, docs/posture.jpg.

set -eu
cd "$(dirname "$0")"

if [ -z "${CHROME:-}" ]; then
  for candidate in \
    "$HOME"/Library/Caches/ms-playwright/chromium-*/chrome-mac-arm64/"Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing" \
    "$HOME"/Library/Caches/ms-playwright/chromium-*/chrome-mac/"Chromium.app/Contents/MacOS/Chromium" \
    "$HOME"/Library/Caches/ms-playwright/chromium-*/chrome-mac-arm64/"Chromium.app/Contents/MacOS/Chromium" \
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
    "/Applications/Chromium.app/Contents/MacOS/Chromium"
  do
    [ -x "$candidate" ] && CHROME="$candidate" && break
  done
fi

if [ -z "${CHROME:-}" ] || [ ! -x "$CHROME" ]; then
  echo "No Chromium found. Run 'npx playwright install chromium' or set CHROME." >&2
  exit 1
fi

shot() {
  id=$1
  width=$2
  height=$3
  "$CHROME" --headless --no-sandbox --hide-scrollbars \
    --window-size="$width,$height" --virtual-time-budget=4000 \
    --screenshot="$PWD/$id.png" "file://$PWD/shots.html?shot=$id" >/dev/null 2>&1
  sips -s format jpeg -s formatOptions 92 "$id.png" --out "$id.jpg" >/dev/null
  rm "$id.png"
  echo "$id.jpg  ${width}x${height}"
}

shot break 1600 1000
shot done 1600 1000
shot posture 1600 720
