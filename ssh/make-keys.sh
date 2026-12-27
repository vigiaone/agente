#!/usr/bin/env bash
# Makes the agent's own SSH keys. Run by a PERSON: ssh-keygen asks for the passphrase, twice per key.
#   make-keys.sh          ~/.ssh/agent_ed25519, which every server of the last ten years accepts
#   make-keys.sh --pq     also ~/.ssh/agent_mldsa44, post-quantum: OpenSSH 10.6 or newer on both sides
set -euo pipefail
DIR="${VIGIA_SSH_DIR:-$HOME/.ssh}"; umask 077; mkdir -p "$DIR/config.d"
make() { # make <file> <type>
  if [ -e "$DIR/$1" ]; then echo "already there: $DIR/$1"; return; fi
  echo "== $1"; ssh-keygen -t "$2" -a 100 -C "agent@$(hostname -s)" -f "$DIR/$1"
  if ssh-keygen -y -P '' -f "$DIR/$1" >/dev/null 2>&1; then
    rm -f "$DIR/$1" "$DIR/$1.pub"; echo "a key without a passphrase was not kept: run it again" >&2; exit 1
  fi
}
make agent_ed25519 ed25519
if [ "${1:-}" = --pq ]; then
  if grep -qx ssh-mldsa44-ed25519 <<< "$(ssh -Q key)"; then make agent_mldsa44 mldsa44-ed25519
  else echo "this OpenSSH ($(ssh -V 2>&1)) has no post-quantum keys: they came in 10.6" >&2; exit 1; fi
fi
