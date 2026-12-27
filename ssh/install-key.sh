#!/bin/sh
# Runs ON THE MANAGED MACHINE, as root: makes the user "agent" and installs the public key that
# comes on stdin. From the work machine, with your own access:
#   scp ssh/install-key.sh ~/.ssh/agent_ed25519.pub you@web-1:
#   ssh -t you@web-1 'sudo sh install-key.sh < agent_ed25519.pub'
# It gives no sudo. Safe to run again; one call per key.
set -eu
[ "$(id -u)" = 0 ] || { echo "run it as root" >&2; exit 1; }
key=$(cat)
case "$key" in *PRIVATE*) echo "that is the PRIVATE key: send the .pub file" >&2; exit 1;; "ssh-"*) ;; *) echo "no public key on stdin" >&2; exit 1;; esac
id agent >/dev/null 2>&1 || useradd --create-home --shell /bin/bash agent
home=$(getent passwd agent | cut -d: -f6)
install -d -m 700 -o agent -g "$(id -gn agent)" "$home/.ssh"
f="$home/.ssh/authorized_keys"; touch "$f"
grep -qxF "$key" "$f" || printf '%s\n' "$key" >> "$f"
chown "agent:$(id -gn agent)" "$f"; chmod 600 "$f"
echo "agent can sign in on $(hostname)"
