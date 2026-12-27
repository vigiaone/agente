#!/usr/bin/env bash
# Puts a backup into a NEW, empty vault. Run by a PERSON. Usage: restore.sh <file.snap>
# Before: ./start.sh, then `bao operator init` and unseal, as for any new vault. What that init
# shows is thrown away by the restore: afterwards the vault opens with the keys of the OLD one.
set -euo pipefail
SNAP=${1:?usage: restore.sh <file.snap>}
. "$(dirname "$0")/lib.sh"
[ -s "$SNAP" ] || die "no such backup: $SNAP"
ready
ask "root token of the NEW, empty vault" ROOT
if api "$ROOT" GET sys/mounts | jq -e '.data | has("secret/")' >/dev/null; then die "this vault is already in use: nothing was changed"; fi
api "$ROOT" POST sys/storage/raft/snapshot-force < "$SNAP" >/dev/null
# The vault closes itself some seconds after a restore. The running process still remembers how many
# keys the new vault asked for, so it is restarted to read that from the restored data.
for _ in $(seq 30); do api none GET sys/health >/dev/null 2>&1 || break; sleep 1; done
docker compose -f "$(dirname "$0")/docker-compose.yml" restart openbao >/dev/null 2>&1 || die "restored, but the container did not restart: do it by hand"
echo "restored. Now open it with two of the OLD vault's keys: docker compose exec openbao bao operator unseal"
