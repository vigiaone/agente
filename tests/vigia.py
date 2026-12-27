#!/usr/bin/env python3
"""bin/vigia and bin/check against a fake module: where the token goes, and where it does not."""
import http.server, json, os, subprocess, sys, tempfile, threading

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
seen, fails = [], []


class H(http.server.BaseHTTPRequestHandler):
    def answer(self):
        body = self.rfile.read(int(self.headers.get("Content-Length") or 0)).decode()
        seen.append((self.command, self.path, self.headers.get("Authorization"), body))
        code = 403 if "forbidden" in self.path else 200
        self.send_response(code); self.end_headers()
        self.wfile.write(json.dumps({"status": "ok", "version": "1.2.3"} if code == 200 else {"error": "forbidden"}).encode())
    do_GET = do_POST = answer
    def log_message(self, *a): pass


s = http.server.HTTPServer(("127.0.0.1", 0), H)
threading.Thread(target=s.serve_forever, daemon=True).start()
AT = "@"  # apart, so that secret scanners do not see a password in an address
tmp = tempfile.mkdtemp(); url = f"http://127.0.0.1:{s.server_port}"
open(tmp + "/modules", "w").write(f"rastreia={url}\nregistra={url}/\nevil=http://example.org\nevila=http://localhost.example.org\nevilb=http://127.0.0.1@example.org\nevilc=http://localhost:1{AT}example.org\nevild=https://good.example@example.org\n")
open(tmp + "/round.json", "w").write(open(ROOT + "/workdir/round.example.json").read())
open(tmp + "/empty.json", "w").write('{"items":[]}')
env = dict(os.environ, VIGIA_AGENT_HOME=tmp, VIGIA_SECRET_CMD="echo tok-of", VIGIA_SSH_CONFIG=tmp + "/none")


def run(*a, **k):
    seen.clear(); return subprocess.run([ROOT + "/bin/" + a[0], *a[1:]], env=dict(env, **k), capture_output=True, text=True, timeout=30)


def ok(what, good, more=""):
    print(("ok    " if good else "FAIL  ") + what, "" if good else more); good or fails.append(what)


r = run("vigia", "rastreia", "findings?open=1"); ok("reads with the module's token", r.returncode == 0 and seen == [("GET", "/api/v1/findings?open=1", "Bearer tok-of RASTREIA_TOKEN", "")], str(seen) + r.stderr)
r = run("vigia", "rastreia", "/api/v1/findings"); ok("accepts the whole path", seen and seen[0][1] == "/api/v1/findings", str(seen))
r = run("vigia", "rastreia", "forbidden"); ok("an error is an error, with the reason", r.returncode != 0 and "forbidden" in r.stdout, r.stdout)
r = run("vigia", "registra", "apps/forgejo"); ok("registra's public pages get no token", seen and seen[0][2] is None, str(seen))
r = run("vigia", "draft", tmp + "/round.json"); ok("hands in a draft", seen and seen[0][:3] == ("POST", "/api/v1/drafts", "Bearer tok-of REGISTRA_TOKEN") and json.loads(seen[0][3])["items"], str(seen) + r.stderr)
r = run("vigia", "draft", tmp + "/empty.json"); ok("not an empty round", r.returncode != 0 and not seen)
for m in ("evil", "evila", "evilb", "evilc", "evild"):
    r = run("vigia", m, "findings"); ok("no token to " + m, r.returncode != 0 and "only goes over https" in r.stderr, r.stderr)
r = run("vigia", "nothere", "findings"); ok("an unknown module says so", r.returncode != 0 and "no address" in r.stderr)
r = run("vigia", "rastreia", "findings", VIGIA_SECRET_CMD="true"); ok("an empty secret stops it", r.returncode != 0 and not seen, r.stderr)
r = run("check"); ok("check asks the modules, and fails when something is missing", "rastreia" in r.stdout and "ok 1.2.3" in r.stdout and r.returncode == 1 and "tok-of" not in r.stdout, r.stdout)
sys.exit(bool(fails))
