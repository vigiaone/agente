#!/usr/bin/env python3
"""The vault from zero, as a person would do it, with throwaway values. Needs Docker.

It uses the compose project agent-vault-test and port 8299, never the real vault, and removes
everything at the end.
"""
import os, pty, re, select, shutil, subprocess, sys, tempfile, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TMP = os.path.realpath(tempfile.mkdtemp(prefix="agent-vault-"))
shutil.copytree(ROOT, TMP + "/repo", ignore=shutil.ignore_patterns(".git"))
REPO, HOME = TMP + "/repo", TMP + "/home"
f = REPO + "/vault/docker-compose.yml"
s = open(f).read().replace("name: agent-vault", "name: agent-vault-test").replace("127.0.0.1:8200:8200", "127.0.0.1:8299:8200")
open(f, "w").write(s)
f = REPO + "/vault/start.sh"
s = open(f).read().replace("agent-vault_tls", "agent-vault-test_tls")
open(f, "w").write(s)
ENV = dict(os.environ, VIGIA_AGENT_HOME=HOME, VIGIA_VAULT_URL="https://127.0.0.1:8299")
PW, fails = "a-throwaway-password", []


def ok(what, good, more=""):
    print(("ok    " if good else "FAIL  ") + what + ("" if good else "  " + more[-400:]))
    good or fails.append(what)


def sh(cmd, inp=None):
    p = subprocess.run(cmd, shell=True, cwd=REPO, env=ENV, input=inp, text=True, capture_output=True, timeout=90, start_new_session=True)
    return p.returncode, p.stdout, p.stderr


def tty(cmd, answers):
    """Runs cmd on a terminal and answers each prompt that ends in ': '."""
    pid, fd = pty.fork()
    if pid == 0:
        os.chdir(REPO); os.execvpe("bash", ["bash", "-c", cmd], ENV)
    out, seen, answers, end = "", 0, list(answers), time.time() + 60
    while time.time() < end:
        if select.select([fd], [], [], 0.3)[0]:
            try: d = os.read(fd, 65536).decode(errors="replace")
            except OSError: break
            if not d: break
            out += d
        if answers and re.search(r": $", out[seen:]):
            time.sleep(0.2); os.write(fd, (answers.pop(0) + "\n").encode()); seen = len(out)
    return os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1]), out


try:
    c, o, e = sh("vault/start.sh"); ok("starts, new", c == 0 and "vault is new" in o, o + e)
    c, o, e = sh("docker compose -f vault/docker-compose.yml exec -T openbao bao operator init -key-shares=3 -key-threshold=2")
    keys, root = re.findall(r"Unseal Key \d: (\S+)", o), re.search(r"Initial Root Token: (\S+)", o).group(1)
    unseal = lambda: [sh(f"docker compose -f vault/docker-compose.yml exec -T openbao bao operator unseal {k}") for k in keys[:2]]
    c, o, e = sh("vault/start.sh"); ok("says it is sealed", c == 0 and "is sealed" in o, o + e)
    unseal(); c, o, e = sh("vault/start.sh"); ok("opens with 2 of 3 keys", "vault is open" in o, o + e)

    c, o = tty("vault/configure.sh", [root, "ana", "short"]); ok("refuses a short password", c != 0 and "too short" in o, o)
    c, o = tty("vault/configure.sh", [root, "ana", PW, PW]); ok("configures, again too", c == 0 and "ready" in o and PW not in o and root not in o, o)
    c, o = tty("vault/configure.sh", [root]); ok("the root token is gone", c != 0 and "did not accept" in o, o)

    c, o, e = sh("bin/secret get X_TOKEN | cat; exit ${PIPESTATUS[0]}".replace("exit ${PIPESTATUS[0]}", "true")); ok("locked before unlock", "is locked" in e, o + e)
    c, o = tty("bin/secret unlock", ["wrong-password-here"]); ok("refuses a wrong password", c != 0, o)
    c, o = tty("printf %s 'tok en\"1' | bin/secret put X_TOKEN", [PW]); ok("a person stores from a pipe", c == 0 and "stored" in o, o)
    c, o = tty("printf %s phrase | bin/secret put --mine SSH_KEY", [PW]); ok("a person stores their own", c == 0, o)
    c, o = tty("bin/secret unlock 2", [PW]); ok("a person unlocks", c == 0 and "2 hours" in o, o)
    ok("the token's file is private", oct(os.stat(HOME + "/token").st_mode)[-3:] == "600")
    c, o, e = sh("bin/secret get X_TOKEN"); ok("the agent reads, value intact", o == 'tok en"1', o + e)
    c, o = tty("bin/secret get X_TOKEN", []); ok("never on a screen", c != 0 and "tok" not in o, o)
    c, o, e = sh("bin/secret run X_TOKEN -- sh -c 'printf %s \"$X_TOKEN\" | wc -c'"); ok("run passes it as a variable", o.strip() == "8", o + e)
    c, o, e = sh("bin/secret run NOPE -- echo ran"); ok("a missing secret stops the command", c != 0 and "ran" not in o, o + e)
    c, o, e = sh("bin/secret list"); ok("lists names only", o.split() == ["X_TOKEN"], o + e)
    probe = ". vault/lib.sh; api \"$(cat \"$VIGIA_AGENT_HOME/token\")\" "
    ok("the agent can't read the person's place", sh(f"bash -c '{probe}GET secret/data/person/SSH_KEY'")[0] != 0)
    ok("the agent can't write", sh(f"bash -c '{probe}POST secret/data/agent/Y'", '{"data":{"value":"x"}}')[0] != 0)
    ok("the agent can't make tokens", sh(f"bash -c '{probe}POST auth/token/create'", "{}")[0] != 0)
    c, o, e = sh("bin/secret put Z </dev/null"); ok("no person, no change", c != 0, o + e)
    c, o, e = sh("vault/backup.sh"); snap = o.strip(); ok("backs up", c == 0 and os.path.getsize(snap) > 1000, o + e)
    raw = subprocess.run(["gzip", "-dc", snap], capture_output=True).stdout
    ok("the backup shows no value", b"tok en" not in raw and b"phrase" not in raw)
    c, o, e = sh("docker compose -f vault/docker-compose.yml exec -T openbao sh -c 'grep -c X_TOKEN /openbao/logs/audit.log; grep -c \"tok en\" /openbao/logs/audit.log'")
    n = o.split(); ok("the audit log has the reads, not the value", len(n) == 2 and int(n[0]) > 0 and n[1] == "0", o + e)

    sh("docker compose -f vault/docker-compose.yml restart"); c, o, e = sh("vault/start.sh"); ok("sealed after a restart", "is sealed" in o, o + e)
    c, o, e = sh("bin/secret run X_TOKEN -- echo ran"); ok("sealed: the command does not run", c != 0 and "ran" not in o, o + e)
    c, o = tty("bin/secret unlock", [PW]); ok("sealed: says so, does not blame the password", c != 0 and "closed" in o and "password of" not in o, o)
    unseal(); time.sleep(3); ok("the data is still there", sh("bin/secret get X_TOKEN")[1] == 'tok en"1')
    T = open(HOME + "/token").read(); sh("bin/secret lock")
    ok("lock ends the token", sh(f"bash -c '. vault/lib.sh; api {T} GET secret/data/agent/X_TOKEN'")[0] != 0 and not os.path.exists(HOME + "/token"))

    # the backup in an empty vault, opened with the first one's keys
    dc = "docker compose -f vault/docker-compose.yml "
    sh(dc + "down"); sh("docker volume rm agent-vault-test_data"); sh("vault/start.sh")
    o = sh(dc + "exec -T openbao bao operator init -key-shares=1 -key-threshold=1")[1]
    k2, r2 = re.search(r"Unseal Key 1: (\S+)", o).group(1), re.search(r"Token: (\S+)", o).group(1)
    sh(dc + f"exec -T openbao bao operator unseal {k2}"); time.sleep(3)
    c, e = tty(f"vault/restore.sh {snap}", [r2]); ok("restores", c == 0, e)
    sh("vault/start.sh"); unseal(); c2, o2 = tty("bin/secret unlock", [PW])
    ok("the restored vault has the data and the people", sh("bin/secret get X_TOKEN")[1] == 'tok en"1', e + o2)
    c, o = tty(f"vault/restore.sh {snap}", [root]); ok("the old root token restores nothing", c != 0, o)
    c, o, e = sh("bin/secret get X_TOKEN"); ok("and the vault is still as it was", o == 'tok en"1', o + e)
finally:
    sh("docker compose -f vault/docker-compose.yml down -v"); shutil.rmtree(TMP, ignore_errors=True)
print("FAILED: " + ", ".join(fails) if fails else "all ok"); sys.exit(bool(fails))
