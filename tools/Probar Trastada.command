#!/bin/bash
# Prueba la trastada diaria: simula un día nuevo, abre Copito, y luego lo reabre
# para comprobar que no repite la trastada el mismo día. Resultado en trastada.txt
cd "$(dirname "$0")"
OUT=trastada.txt
APP=/Applications/Copito.app/Contents/MacOS/Copito
dump() {
  echo "mischiefDay=$(defaults read com.santi.copito mischiefDay 2>/dev/null) kind=$(defaults read com.santi.copito mischiefKind 2>/dev/null) undone=$(defaults read com.santi.copito mischiefUndone 2>/dev/null)"
  echo "yard mischief items: $(defaults read com.santi.copito yard 2>/dev/null | grep -c 'mischief = 1')"
}
{
  echo "== $(date)"
  pkill -x Copito; sleep 1
  defaults write com.santi.copito mischiefDay ""
  echo "-- antes:"; dump
  COPITO_DEBUG=1 "$APP" > /tmp/copito_run1.log 2>&1 &
  sleep 14
  echo "-- primer arranque del día:"; dump
  grep -i "trastada" /tmp/copito_run1.log
  pkill -x Copito; sleep 2
  COPITO_DEBUG=1 "$APP" > /tmp/copito_run2.log 2>&1 &
  sleep 12
  echo "-- segundo arranque, mismo día (no debe repetir):"; dump
  echo "trastadas en el segundo arranque: $(grep -ci 'trastada' /tmp/copito_run2.log)"
  pkill -x Copito; sleep 1
  open /Applications/Copito.app
  echo "hecho"
} > "$OUT" 2>&1
osascript -e 'tell application "Terminal" to close (every window whose name contains "Probar Trastada")' >/dev/null 2>&1 &
