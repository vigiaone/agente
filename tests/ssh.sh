#!/usr/bin/env bash
# The SSH keys, install-key.sh and bin/check against two throwaway servers. Needs Docker.
# shellcheck disable=SC2181,SC2319,SC2001 # each check reads $? on purpose
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1; T=$(mktemp -d); T=$(cd "$T" && pwd -P); C="agent-ssh-test-$$"; bad=0
trap 'docker rm -f "$C" >/dev/null 2>&1; rm -rf "$T"' EXIT
ok() { if [ "$1" = 0 ]; then echo "ok    $2"; else echo "FAIL  $2"; bad=1; fi; }
export VIGIA_SSH_DIR="$T/ssh" VIGIA_AGENT_HOME="$T/home" VIGIA_SSH_CONFIG="$T/ssh/config.d/agent"; mkdir -p "$T/home"
cat > "$T/ask" <<'A'
#!/bin/sh
echo "${TEST_PASS}"
A
chmod +x "$T/ask"; export SSH_ASKPASS="$T/ask" SSH_ASKPASS_REQUIRE=force
TEST_PASS='' ssh/make-keys.sh >/dev/null 2>&1; [ $? -ne 0 ] && [ ! -e "$T/ssh/agent_ed25519" ]; ok $? "refuses a key without a passphrase"
export TEST_PASS=a-throwaway-phrase; pq=; ! grep -qx ssh-mldsa44-ed25519 <<< "$(ssh -Q key)" || pq=--pq
ssh/make-keys.sh $pq >/dev/null 2>&1; ok $? "makes the keys ${pq:-(this OpenSSH has no post-quantum keys)}"
docker run -d --name "$C" -p 127.0.0.1::22 debian:13-slim sh -c 'apt-get -qq update && apt-get -qq install -y openssh-server >/dev/null && mkdir -p /run/sshd && exec /usr/sbin/sshd -D' >/dev/null
for _ in $(seq 60); do docker exec "$C" pgrep sshd >/dev/null 2>&1 || docker exec "$C" sh -c 'ls /run/sshd.pid' >/dev/null 2>&1 && break; sleep 1; done
port=$(docker port "$C" 22 | head -1 | sed 's/.*://')
docker cp -q ssh/install-key.sh "$C:/k.sh"
docker exec -i "$C" sh /k.sh < "$T/ssh/agent_ed25519" >/dev/null 2>&1; [ $? -ne 0 ]; ok $? "refuses the private key"
docker exec -i "$C" sh /k.sh < "$T/ssh/agent_ed25519.pub" >/dev/null && docker exec -i "$C" sh /k.sh < "$T/ssh/agent_ed25519.pub" >/dev/null; ok $? "installs the public key, twice"
[ "$(docker exec "$C" sh -c 'wc -l < /home/agent/.ssh/authorized_keys')" = 1 ]; ok $? "only once in the file"
docker exec "$C" sh -c 'echo untouched > /root/target && chmod 644 /root/target && mv /home/agent/.ssh/authorized_keys /home/agent/keep && ln -s /root/target /home/agent/.ssh/authorized_keys'
docker exec -i "$C" sh /k.sh < "$T/ssh/agent_ed25519.pub" >/dev/null 2>&1
[ "$(docker exec "$C" sh -c 'cat /root/target; stat -c %U /root/target' | tr '\n' ' ')" = "untouched root " ]; ok $? "a link in the agent home does not lead root elsewhere"
docker exec "$C" mv /home/agent/keep /home/agent/.ssh/authorized_keys
sed -E "s#^  HostName .*#  HostName 127.0.0.1#; s#^  Port .*##; s#ProxyJump.*#Port $port#; s#~/.ssh/#$T/ssh/#" ssh/config.example > "$VIGIA_SSH_CONFIG"
sed -i.bak "s#^  HostName 127.0.0.1#&\n  Port $port\n  UserKnownHostsFile $T/known#" "$VIGIA_SSH_CONFIG"
eval "$(ssh-agent -s)" >/dev/null; trap 'ssh-agent -k >/dev/null; docker rm -f "$C" >/dev/null 2>&1; rm -rf "$T"' EXIT
out=$(bin/check 2>&1); [ $? -ne 0 ] && grep -q FAIL <<< "$out"; ok $? "an unknown host key stops, it does not ask"
ssh-keyscan -p "$port" 127.0.0.1 > "$T/known" 2>/dev/null
ssh-add -t 60 "$T/ssh/agent_ed25519" >/dev/null 2>&1; ok $? "a person unlocks the key"
out=$(bin/check 2>&1); [ "$(grep -c '^ok .*Debian' <<< "$out")" = 3 ]; ok $? "check signs in to every machine"; echo "$out" | sed 's/^/      /'
docker exec "$C" sh -c 'su agent -c "sudo -n true"' >/dev/null 2>&1; [ $? -ne 0 ]; ok $? "the agent has no sudo"
exit $bad
