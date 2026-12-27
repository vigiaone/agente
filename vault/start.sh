#!/usr/bin/env bash
# Starts the vault: makes its certificate the first time, then runs the container.
# Safe to run again. It never sees or prints a secret of the vault.
set -euo pipefail
cd "$(dirname "$0")"
CONF="${VIGIA_AGENT_HOME:-$HOME/.config/vigia-agent}"
umask 077
mkdir -p "$CONF"

if ! docker compose run --rm --no-deps -T --entrypoint test openbao -s /openbao/tls/key.pem 2>/dev/null; then
  tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
  cat > "$tmp/req.cnf" <<'CNF'
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = agent-vault
[ext]
subjectAltName = DNS:localhost, IP:127.0.0.1
basicConstraints = critical, CA:TRUE
keyUsage = critical, digitalSignature, keyCertSign
extendedKeyUsage = serverAuth
subjectKeyIdentifier = hash
CNF
  openssl ecparam -name prime256v1 -genkey -noout -out "$tmp/key.pem"
  openssl req -x509 -new -key "$tmp/key.pem" -sha256 -days 1825 -config "$tmp/req.cnf" -out "$tmp/cert.pem"
  # the key goes to the container's volume only; the certificate also stays here, to check the vault
  tar -C "$tmp" -cf - key.pem cert.pem | docker compose run --rm --no-deps -T --user root \
    --cap-add CHOWN --cap-add DAC_OVERRIDE --cap-add FOWNER -v agent-vault_tls:/tls --entrypoint sh openbao \
    -c 'tar -C /tls -xf - && chown -R openbao:openbao /tls && chmod 700 /tls && chmod 600 /tls/key.pem' >/dev/null
  cp "$tmp/cert.pem" "$CONF/vault.pem"
  echo "certificate made: $CONF/vault.pem"
fi

docker compose up -d --wait
code=0; status=$(docker compose exec -T openbao bao status 2>/dev/null) || code=$? # 2 is sealed
if [ "$code" = 0 ]; then echo "the vault is open"; exit 0; fi
if grep -Eq '^Initialized +true' <<< "$status"; then
  cat <<'TXT'
The vault is sealed, as after every restart. Open it in YOUR terminal, twice, with two different keys:
  docker compose exec openbao bao operator unseal
TXT
else
  cat <<'TXT'
The vault is new. In YOUR terminal, never through the agent:
  docker compose exec openbao bao operator init -key-shares=3 -key-threshold=2
It shows 3 keys and a root token, once. Keep the keys in different places (your password
manager, a sheet of paper): two of them open the vault, and without them nothing does. Then:
  docker compose exec openbao bao operator unseal      # twice, with two different keys
  ./configure.sh                                       # asks for the root token
TXT
fi
