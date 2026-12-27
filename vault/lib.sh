# shellcheck shell=bash
# Talks to the vault. A token never goes on a command line: curl reads it from a pipe.
VIGIA_AGENT_HOME="${VIGIA_AGENT_HOME:-$HOME/.config/vigia-agent}"
VAULT_URL="${VIGIA_VAULT_URL:-https://127.0.0.1:8200}"
VAULT_CERT="${VIGIA_VAULT_CERT:-$VIGIA_AGENT_HOME/vault.pem}"

die() { echo "$*" >&2; exit 1; }

# api <token> <method> <path>: the body, if any, comes on stdin; fails on any HTTP error.
# -q: a ~/.curlrc with "insecure" must not switch the certificate check off.
api() {
  local token=$1 method=$2 path=$3 args=()
  [ "$method" = GET ] || [ "$method" = LIST ] || args=(--data-binary @-)
  curl -q -sS --fail --max-time 15 --cacert "$VAULT_CERT" -X "$method" \
    ${args[@]+"${args[@]}"} -K <(printf 'header = "X-Vault-Token: %s"\n' "$token") "$VAULT_URL/v1/$path"
}

# ask <what> <variable>: a hidden answer, always from the terminal
ask() {
  local answer
  { printf '%s: ' "$1" > /dev/tty; } 2>/dev/null || die "this needs a person at a terminal"
  IFS= read -rs answer < /dev/tty; echo > /dev/tty
  [ -n "$answer" ] || die "nothing typed"
  printf -v "$2" '%s' "$answer"
}

# ready: an open vault takes some seconds to answer after the last key; a closed one never does
ready() {
  local i
  for i in 1 2 3 4 5 6 7 8 9 10; do
    if api none GET sys/health >/dev/null 2>&1; then return; fi
    [ "$i" = 10 ] || sleep 1
  done
  die "the vault is closed or not running: vault/start.sh says what to do"
}

# login <variable>: a short token of the PERSON, from their password
login() {
  local user password got
  [ -s "$VIGIA_AGENT_HOME/user" ] || die "no user yet: run vault/configure.sh"
  ready
  user=$(cat "$VIGIA_AGENT_HOME/user")
  ask "vault password of $user" password
  got=$(PASSWORD=$password jq -n '{password: env.PASSWORD}' | api none POST "auth/userpass/login/$user" | jq -re .auth.client_token) \
    || die "the vault did not accept the password"
  printf -v "$1" '%s' "$got"
}
logout() { api "$1" POST auth/token/revoke-self < /dev/null > /dev/null || echo "warning: the vault did not end this token; it ends by itself in some hours" >&2; }
