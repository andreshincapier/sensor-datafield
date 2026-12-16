#!/bin/bash
# Usage: tools/sim-run.sh <prg> <device> <seconds> [monkeydo extra args...]
# Runs the PRG in a freshly started Connect IQ simulator for <seconds> and prints its console
# output. The simulator is restarted on every run: pushing a second app into a simulator whose
# previous monkeydo session was killed often hangs.
# The simulator is left open at the end so the last state stays visible.
source "$(dirname "$0")/env.sh"
PRG="$1"; DEV="$2"; SECS="${3:-30}"; shift 3 || true
SIM="ConnectIQ.app/Contents/MacOS/simulator"
pkill -f "com.garmin.monkeybrains.monkeydodeux" 2>/dev/null
pkill -f "$SIM" 2>/dev/null
n=0; while pgrep -f "$SIM" >/dev/null && [ $n -lt 40 ]; do sleep 0.25; n=$((n+1)); done
sleep 1
n=0; up=0
until nc -z localhost 1234 2>/dev/null; do
  if pgrep -f "$SIM" >/dev/null; then
    # now and then a fresh simulator comes up without ever listening: start it again
    up=$((up+1))
    if [ $up -gt 20 ]; then pkill -f "$SIM" 2>/dev/null; sleep 3; up=0; fi
  else
    # (re)issue the launch request until the process exists: right after a kill the first one can be lost
    open -g -a "$SDK/bin/ConnectIQ.app"; up=0
  fi
  n=$((n+1)); [ $n -gt 120 ] && { echo "simulator did not open port 1234"; exit 1; }
  sleep 1
done
sleep 2
LOG="$(mktemp -t simrun)"
"$SDK/bin/monkeydo" "$PRG" "$DEV" "$@" > "$LOG" 2>&1 &
PID=$!
# stop early when monkeydo exits by itself (unit tests do)
t=0; while [ $t -lt "$SECS" ] && kill -0 $PID 2>/dev/null; do sleep 1; t=$((t+1)); done
pkill -f "com.garmin.monkeybrains.monkeydodeux" 2>/dev/null
kill $PID 2>/dev/null
wait $PID 2>/dev/null
cat "$LOG"; rm -f "$LOG"
echo "[sim-run finished after ${t}s]"
