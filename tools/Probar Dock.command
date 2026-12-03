#!/bin/bash
# Prueba qué datos del Dock se pueden leer. Escribe tools/probe.txt.
cd "$(dirname "$0")"
xcrun swiftc -O probe.swift -o /tmp/copito_probe 2>probe_build.txt && /tmp/copito_probe "$(pwd)/probe.txt"
