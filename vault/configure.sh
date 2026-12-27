#!/usr/bin/env bash
# Run once by a PERSON, after `bao operator init` and unseal: makes the place for the secrets, the
# agent's and the person's policies and the person's sign-in, then throws the root token away.
set -euo pipefail
cd "$(dirname "$0")"
. ./lib.sh
command -v jq >/dev/null || die "jq is missing"
[ -s "$VAULT_CERT" ] || die "no certificate at $VAULT_CERT: run ./start.sh first"

ready
ask "root token (from bao operator init)" ROOT
api "$ROOT" GET auth/token/lookup-self >/dev/null || die "the vault did not accept this token"
has() { api "$ROOT" GET "$1" | jq -e --arg k "$2" '.data | has($k)' >/dev/null; }

has sys/mounts secret/ || api "$ROOT" POST sys/mounts/secret >/dev/null <<< '{"type":"kv","options":{"version":"2"}}'
has sys/auth userpass/ || api "$ROOT" POST sys/auth/userpass >/dev/null <<< '{"type":"userpass"}'
for p in agent person; do
  jq -Rs '{policy: .}' "policies/$p.hcl" | api "$ROOT" PUT "sys/policies/acl/$p" >/dev/null
done
# the agent's token: only its policy, at most 12 hours, whatever anyone asks for
api "$ROOT" POST auth/token/roles/agent >/dev/null \
  <<< '{"allowed_policies":["agent"],"orphan":true,"renewable":false,"token_explicit_max_ttl":"12h","token_no_default_policy":true}'

printf 'your name in the vault [%s]: ' "$(id -un)" > /dev/tty; read -r NAME < /dev/tty; NAME=${NAME:-$(id -un)}
[[ "$NAME" =~ ^[a-z0-9._-]+$ ]] || die "use only lower-case letters, numbers, dot, dash and underscore"
ask "a password for $NAME (12 characters or more)" P1
[ ${#P1} -ge 12 ] || die "too short"
ask "again" P2
[ "$P1" = "$P2" ] || die "the two are different"
PASSWORD=$P1 jq -n '{password: env.PASSWORD, token_policies: ["person"], token_ttl: "15m", token_max_ttl: "1h"}' \
  | api "$ROOT" POST "auth/userpass/users/$NAME" >/dev/null
printf '%s\n' "$NAME" > "$VIGIA_AGENT_HOME/user"

# only after proving that the person's sign-in works
T=$(PASSWORD=$P1 jq -n '{password: env.PASSWORD}' | api none POST "auth/userpass/login/$NAME" | jq -re .auth.client_token)
api "$T" GET sys/policies/acl/agent >/dev/null
logout "$T"; api "$ROOT" POST auth/token/revoke-self < /dev/null >/dev/null
echo "ready. The root token no longer works; you sign in as $NAME. Next: bin/secret unlock"
