#!/usr/bin/env bash
# Copies the whole vault to a file, while it runs. The file is encrypted: it opens only with the
# keys of `bao operator init`. Keep a copy on another machine. Usage: backup.sh [directory]
set -euo pipefail
. "$(dirname "$0")/lib.sh"
DIR="${1:-$VIGIA_AGENT_HOME/backups}"; umask 077; mkdir -p "$DIR"
[ -s "$VIGIA_AGENT_HOME/token" ] || die "the vault is locked for the agent: bin/secret unlock"
OUT="$DIR/vault-$(date +%Y%m%d-%H%M%S).snap"
api "$(cat "$VIGIA_AGENT_HOME/token")" GET sys/storage/raft/snapshot > "$OUT.part" || { rm -f "$OUT.part"; die "no backup made"; }
gzip -t < "$OUT.part" 2>/dev/null || { rm -f "$OUT.part"; die "the vault answered something that is not a backup"; }
mv "$OUT.part" "$OUT"; echo "$OUT"
