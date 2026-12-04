#!/bin/bash
# Builds Copito, copies it to Applications and opens it.
set -euo pipefail
cd "$(dirname "$0")"
exec > >(tee install.log) 2>&1

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Apple's developer tools are missing. The installer will open now:"
  echo "install them, then double-click this file again."
  xcode-select --install || true
  exit 1
fi

bash build.sh

echo "Copying to Applications..."
pkill -x Copito 2>/dev/null || true
# Wait until the old copy has really quit, or macOS refuses to open the new one (error -600).
for _ in $(seq 1 20); do pgrep -x Copito >/dev/null || break; sleep 0.25; done
pkill -9 -x Copito 2>/dev/null || true
rm -rf /Applications/Copito.app
cp -R Copito.app /Applications/
xattr -dr com.apple.quarantine /Applications/Copito.app 2>/dev/null || true
touch /Applications/Copito.app   # so Finder refreshes the icon

sleep 0.5
open /Applications/Copito.app || { sleep 2; open /Applications/Copito.app; }
echo ""
echo "Done. Look for the ❄ snowflake in the menu bar."
echo "To start it automatically: snowflake menu → Open at Login."
