#!/usr/bin/env bash
# turn.sh: run a heavy command when no other session on this machine is running one.
# bash and flock only. Without flock the command runs at once.
#
# A test suite sizes its workers for the whole machine. Three suites started by three
# sessions ask for three machines, and the slow ones then fail on timeouts and run again.

set -uo pipefail

usage() {
  cat <<'EOF'
usage: turn.sh [--wait SECONDS] [--slots N] -- COMMAND [ARG...]

Waits for a free slot, runs COMMAND, and exits with COMMAND's own exit code.
Wrap a compound command as: turn.sh -- bash -c 'npm test && npm run lint'

  --wait SECONDS   longest wait before running anyway (default 240)
  --slots N        commands allowed at once (default 1, or MANA_TURN_SLOTS)

MANA_TURN_SLOTS=0 turns waiting off. Locks live in /tmp/mana-turn-<uid>, or
MANA_TURN_DIR. The kernel frees a slot when its holder exits, however it exits.
Notices go to stderr. Exit 64 is a usage error.
EOF
}

die() {
  echo "turn.sh: $*" >&2
  exit 64
}

wait_for=240
slots=${MANA_TURN_SLOTS:-1}
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --wait) [ $# -ge 2 ] || die "--wait needs SECONDS"; wait_for="$2"; shift 2 ;;
    --slots) [ $# -ge 2 ] || die "--slots needs N"; slots="$2"; shift 2 ;;
    --) shift; break ;;
    *) die "expected -- before the command (got '$1')" ;;
  esac
done
[ $# -gt 0 ] || die "no command given"
[[ "$wait_for" =~ ^[0-9]+$ ]] || die "--wait must be a whole number of seconds"
[[ "$slots" =~ ^[0-9]+$ ]] || die "slots must be a whole number"

# A command that already holds a turn must not wait for itself.
if [ "$slots" -eq 0 ] || [ -n "${MANA_TURN_HELD:-}" ]; then
  exec "$@"
fi
if ! command -v flock >/dev/null 2>&1; then
  echo "turn.sh: flock is not installed; running without waiting" >&2
  exec "$@"
fi

dir=${MANA_TURN_DIR:-/tmp/mana-turn-$(id -u)}
if [ -L "$dir" ] || ! mkdir -p "$dir" 2>/dev/null || [ ! -O "$dir" ] || ! chmod 700 "$dir" 2>/dev/null; then
  echo "turn.sh: cannot use $dir; running without waiting" >&2
  exec "$@"
fi

take_slot() {
  local i
  for ((i = 1; i <= slots; i++)); do
    { exec 9>"$dir/slot.$i"; } 2>/dev/null || continue
    flock -n 9 && return 0
    exec 9>&-
  done
  return 1
}

started=$SECONDS
told=0
until take_slot; do
  if [ $((SECONDS - started)) -ge "$wait_for" ]; then
    echo "turn.sh: no free slot after ${wait_for}s; running anyway" >&2
    exec "$@"
  fi
  if [ "$told" = 0 ]; then
    echo "turn.sh: another heavy command is running; waiting up to ${wait_for}s" >&2
    told=1
  fi
  sleep 1
done
[ "$told" = 0 ] || echo "turn.sh: started after $((SECONDS - started))s" >&2

# The command does not inherit the lock, so a process it leaves behind cannot keep the slot.
MANA_TURN_HELD=1 "$@" 9>&-
