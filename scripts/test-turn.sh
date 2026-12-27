#!/usr/bin/env bash
# Offline fixtures for turn.sh: exclusion, exit codes, and every way out of waiting.
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
TURN="$ROOT/skills/cast/scripts/turn.sh"
TMP=$(mktemp -d)
leftover=""
trap '[ -z "$leftover" ] || kill "$leftover" 2>/dev/null || true; rm -rf "$TMP"' EXIT
export MANA_TURN_DIR="$TMP/locks"
unset MANA_TURN_SLOTS MANA_TURN_HELD

fail=0
check() {
  if [ "$2" = "$3" ]; then echo "ok $1"
  else printf 'FAIL %s: expected %s, got %s\n' "$1" "$2" "$3" >&2; fail=1
  fi
}
exit_of() { local ec=0; "$@" >"$TMP/out" 2>"$TMP/err" || ec=$?; echo "$ec"; }

check 'exit code passes through' 7 "$(exit_of bash "$TURN" -- bash -c 'exit 7')"
check 'arguments keep their spaces' 'a b|c' "$(bash "$TURN" -- printf '%s|%s' 'a b' c)"
check 'missing command is a usage error' 64 "$(exit_of bash "$TURN" --wait 1 --)"
check 'missing separator is a usage error' 64 "$(exit_of bash "$TURN" true)"
check 'a bad wait is a usage error' 64 "$(exit_of bash "$TURN" --wait soon -- true)"

if ! command -v flock >/dev/null 2>&1; then
  check 'runs without flock' 0 "$(exit_of bash "$TURN" -- true)"
  exit "$fail"
fi

# Each command records whether another one was inside at the same time.
cat > "$TMP/job" <<'JOB'
#!/usr/bin/env bash
mkdir "$1/inside" 2>/dev/null || echo overlap >> "$1/overlaps"
sleep 0.5
rmdir "$1/inside" 2>/dev/null || true
echo done >> "$1/finished"
JOB
chmod +x "$TMP/job"
for _ in 1 2 3; do bash "$TURN" --wait 60 -- "$TMP/job" "$TMP" 2>/dev/null & done
wait
check 'every waiting command runs' 3 "$(grep -c done "$TMP/finished")"
check 'commands take turns' no "$([ -e "$TMP/overlaps" ] && echo yes || echo no)"

hold() { # hold SLOTS: occupy one slot until released
  rm -f "$TMP/held" "$TMP/release"
  bash "$TURN" --slots "$1" -- bash -c 'touch "$1/held"; while [ ! -e "$1/release" ]; do sleep 0.1; done' _ "$TMP" &
  holder=$!
  while [ ! -e "$TMP/held" ]; do sleep 0.05; done
}
release() { touch "$TMP/release"; wait "$holder"; }

hold 1
check 'a full wait runs anyway' 5 "$(exit_of bash "$TURN" --wait 1 -- bash -c 'exit 5')"
check 'and says so' 1 "$(grep -c 'running anyway' "$TMP/err")"
check 'zero slots never waits' 0 "$(MANA_TURN_SLOTS=0 exit_of bash "$TURN" --wait 60 -- true)"
check 'zero slots is silent' '' "$(cat "$TMP/err")"
check 'a second slot is free' '' "$(bash "$TURN" --slots 2 --wait 60 -- true 2>&1)"
release

check 'a nested turn does not wait for itself' '' \
  "$(bash "$TURN" -- bash "$TURN" --wait 60 -- true 2>&1)"

# A server the suite leaves behind must not hold the slot.
bash "$TURN" -- bash -c 'sleep 60 >/dev/null 2>&1 & echo $! > "$1/pid"' _ "$TMP"
leftover=$(cat "$TMP/pid")
check 'a leftover process does not hold the slot' '' "$(bash "$TURN" --wait 60 -- true 2>&1)"

mkdir "$TMP/elsewhere"; ln -s "$TMP/elsewhere" "$TMP/link"
check 'an unsafe lock directory still runs the command' 3 \
  "$(MANA_TURN_DIR="$TMP/link" exit_of bash "$TURN" -- bash -c 'exit 3')"
exit "$fail"
