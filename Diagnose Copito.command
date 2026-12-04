#!/bin/bash
# Runs Copito with debug logging for 15 s and saves the output to diagnostics.txt
cd "$(dirname "$0")"
LOG="diagnostics.txt"
{
  echo "== $(date)"; sw_vers; uname -m
  echo "== source version: $(cat VERSION 2>/dev/null) ($(git rev-parse --short HEAD 2>/dev/null || echo no git))"
  echo "== installed version: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' /Applications/Copito.app/Contents/Info.plist 2>/dev/null || echo none) build $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' /Applications/Copito.app/Contents/Info.plist 2>/dev/null)"
  echo "== Copito processes before:"; pgrep -lf Copito || echo "none"
  pkill -x Copito 2>/dev/null; sleep 1
  # Preferences without personal data: your message and wallpaper paths are hidden.
  echo "== preferences (personal values hidden):"
  defaults read com.santi.copito 2>&1 \
    | sed -E 's/^( *(message|wallpaper|originalWallpaper) = ).*/\1"<hidden>";/'
  echo "== building:"
} > "$LOG"
bash build.sh >> "$LOG" 2>&1 || { echo "== BUILD FAILED" >> "$LOG"; exit 1; }
rm -rf /Applications/Copito.app && cp -R Copito.app /Applications/ && xattr -dr com.apple.quarantine /Applications/Copito.app 2>/dev/null
echo "== launch:" >> "$LOG"
COPITO_DEBUG=1 /Applications/Copito.app/Contents/MacOS/Copito >> "$LOG" 2>&1 &
PID=$!
sleep 15
if kill -0 $PID 2>/dev/null; then echo "== still running after 15 s (pid $PID)" >> "$LOG"; else wait $PID; echo "== exited with code $?" >> "$LOG"; fi
echo "== recent crash reports:" >> "$LOG"
ls -t ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i copito | head -3 >> "$LOG"
F=$(ls -t ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i copito | head -1)
[ -n "$F" ] && head -80 ~/Library/Logs/DiagnosticReports/"$F" >> "$LOG"
echo "== Copito.log (last 60 lines):" >> "$LOG"
tail -60 ~/Library/Logs/Copito.log >> "$LOG" 2>/dev/null || echo "(none)" >> "$LOG"
# Replace your home folder (it contains your user name) with ~ everywhere in the log.
sed -i '' "s|$HOME|~|g" "$LOG" 2>/dev/null || true
echo "Diagnostics saved to $(pwd)/$LOG (no personal data: you can share it)"
