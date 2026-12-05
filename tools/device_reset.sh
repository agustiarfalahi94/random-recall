#!/usr/bin/env bash
# The app-stop rule as one command (AGENTS.md → "Device testing hygiene").
#
# A device left with the app in the foreground keeps screen, sensors and ads
# alive: it heats up and drains overnight. The rule is to force-stop before the
# turn ends, which is easy to forget and easy to run twice.
#
# Usage:
#     tools/device_reset.sh                 # every attached device
#     tools/device_reset.sh <serial>        # one device (adb devices -l)
#
# Exit code 0 = the app is not running on every target, 1 = a target failed.
set -u

PACKAGE="com.inkpebble.randomrecall"

if ! command -v adb >/dev/null 2>&1; then
  echo "FAIL: adb is not on PATH" >&2
  exit 1
fi

targets=()
if [ "$#" -gt 0 ]; then
  targets+=("$1")
else
  while IFS= read -r serial; do
    [ -n "$serial" ] && targets+=("$serial")
  done < <(adb devices | awk 'NR>1 && $2 == "device" { print $1 }')
fi

if [ "${#targets[@]}" -eq 0 ]; then
  echo "No device attached — nothing to stop."
  exit 0
fi

status=0
for serial in "${targets[@]}"; do
  if out=$(adb -s "$serial" shell am force-stop "$PACKAGE" 2>&1); then
    # The command is silent on success; `pidof` empty is the proof.
    pid=$(adb -s "$serial" shell pidof "$PACKAGE" 2>/dev/null | tr -d '\r')
    if [ -z "$pid" ]; then
      echo "$serial: $PACKAGE stopped"
    else
      echo "$serial: still running (pid $pid)" >&2
      status=1
    fi
  else
    echo "$serial: force-stop failed: $out" >&2
    status=1
  fi
done

exit "$status"
