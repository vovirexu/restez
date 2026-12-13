#!/bin/sh
# Renders the README shots and the installer art from the HTML sources.
#
# Uses the Chromium that Playwright installs, or any Chrome on the Mac.
# Point CHROME at another build if you have one.
#
#   ./docs/export.sh          writes break.jpg, done.jpg, posture.jpg
#   ./docs/export.sh hero     writes hero.png
#   ./docs/export.sh social   writes social.jpg
#   ./docs/export.sh dmg      writes dmg-background.png and @2x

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

# Chromium otherwise reads the Mac keychain to encrypt its profile, and macOS
# asks for the login password every run. A throwaway profile with a mock
# keychain keeps the prompts off the screen.
PROFILE="${TMPDIR:-/tmp}/restez-shots-profile"
CHROME_FLAGS="--headless --no-sandbox --hide-scrollbars --use-mock-keychain
  --password-store=basic --no-first-run --no-default-browser-check
  --user-data-dir=$PROFILE"

shot() {
  id=$1
  width=$2
  height=$3
  "$CHROME" $CHROME_FLAGS \
    --window-size="$width,$height" --virtual-time-budget=4000 \
    --screenshot="$PWD/$id.png" "file://$PWD/shots.html?shot=$id" >/dev/null 2>&1
  sips -s format jpeg -s formatOptions 92 "$id.png" --out "$id.jpg" >/dev/null
  rm "$id.png"
  echo "$id.jpg  ${width}x${height}"
}

# The README hero lives in its own page: one 1600x1120 canvas. PNG with alpha,
# so the 20px corners show GitHub's background in either theme.
hero() {
  "$CHROME" $CHROME_FLAGS --default-background-color=00000000 --force-device-scale-factor=2 \
    --window-size=1600,1120 --virtual-time-budget=4000 \
    --screenshot="$PWD/hero.png" "file://$PWD/hero.html" >/dev/null 2>&1
  sips -Z 1600 hero.png >/dev/null
  echo "hero.png  1600x1120"
}

# The GitHub social preview: one 1280x640 canvas, rendered at 2x.
social() {
  "$CHROME" $CHROME_FLAGS --force-device-scale-factor=2 \
    --window-size=1280,640 --virtual-time-budget=4000 \
    --screenshot="$PWD/social.png" "file://$PWD/social.html" >/dev/null 2>&1
  sips -Z 1280 -s format jpeg -s formatOptions 90 social.png --out social.jpg >/dev/null
  rm social.png
  echo "social.jpg  1280x640"
}

if [ "${1:-}" = "dmg" ]; then
  "$CHROME" $CHROME_FLAGS --force-device-scale-factor=2 \
    --window-size=640,400 --virtual-time-budget=4000 \
    --screenshot="$PWD/dmg-background@2x.png" "file://$PWD/dmg.html" >/dev/null 2>&1
  sips -Z 640 dmg-background@2x.png --out dmg-background.png >/dev/null
  echo "dmg-background.png  640x400"
  echo "dmg-background@2x.png  1280x800"
  exit 0
fi

if [ "${1:-}" = "hero" ]; then
  hero
  exit 0
fi

if [ "${1:-}" = "social" ]; then
  social
  exit 0
fi

shot break 1600 1000
shot done 1600 1000
shot posture 1600 600
