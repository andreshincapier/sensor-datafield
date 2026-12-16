#!/bin/bash
# Shared environment for build/run scripts. Sourced, not executed.
# SDK: whatever the Connect IQ SDK Manager has set as "current".
CIQ_HOME="$HOME/Library/Application Support/Garmin/ConnectIQ"
SDK="$(tr -d '\r\n' < "$CIQ_HOME/current-sdk.cfg")"; SDK="${SDK%/}"
# The Monkey C tooling is documented for Java 11+; use it when available.
if J11="$(/usr/libexec/java_home -v 11+ 2>/dev/null)"; then export JAVA_HOME="$J11"; export PATH="$JAVA_HOME/bin:$PATH"; fi
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Signing key, never copied into this project: CIQ_DEVELOPER_KEY if set, else this project's own
# .keys/developer_key.der if you put one there, else the Workout Page one, used where it is.
KEY="${CIQ_DEVELOPER_KEY:-$ROOT/.keys/developer_key.der}"
[ -f "$KEY" ] || KEY="$ROOT/../workout-page-field/.keys/developer_key.der"
