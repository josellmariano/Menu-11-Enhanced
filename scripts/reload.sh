#!/bin/sh
# Restart Plasma so MSP Menu's QML changes load, then show MSP Menu's log lines.
plasmashell --replace > "$HOME/plasma-log.txt" 2>&1 &
disown 2>/dev/null
sleep "${1:-4}"
echo "--- MSP Menu log (open the menu, then run: grep -aE 'msp.menu|MSPDEBUG' ~/plasma-log.txt) ---"
grep -aE "msp.menu|MSPDEBUG" "$HOME/plasma-log.txt" || echo "(no MSP Menu messages yet)"
