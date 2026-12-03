#!/bin/bash
cd "$(dirname "$0")"
screencapture -x -R 470,30,920,580 captura.png
osascript -e 'tell application "Terminal" to close (every window whose name contains "Captura")' >/dev/null 2>&1 &
