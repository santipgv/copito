#!/bin/bash
cd "$(dirname "$0")"
xcrun swiftc -O wprobe.swift -o /tmp/wprobe > wprobe.txt 2>&1 && /tmp/wprobe >> wprobe.txt 2>&1
echo "hecho" >> wprobe.txt
osascript -e 'tell application "Terminal" to close (every window whose name contains "Probar Widgets")' >/dev/null 2>&1 &
