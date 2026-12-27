# AGENTS.md — agente

Shell scripts, templates and documents that prepare a machine for an agent to work with Vigia. If you
came to **set up a machine**, follow `skills/vigia-agent-setup/SKILL.md`; the rest of this file is for
changing the repository.

## Commands

```sh
shellcheck -x -P vault bin/* vault/*.sh ssh/*.sh kubernetes/*.sh tests/*.sh
python3 tests/vigia.py && python3 tests/docs.py      # what the pipeline runs
python3 tests/vault.py                               # Docker, about a minute
tests/ssh.sh                                         # Docker, about a minute
tests/kubernetes.sh                                  # Docker and k3d
```

The tests with Docker use throwaway names, ports and directories, never the vault or the keys of whoever
runs them. Run the ones of the part you changed.

## Rules

1. Scripts run on bash 3.2 (macOS) and on Linux. `ssh/install-key.sh` is plain sh: it runs on servers.
2. A secret never goes on a command line, on a screen or in a file, except the agent's own short token
   (0600). curl reads tokens from a pipe (`-K <(...)`) and never obeys `~/.curlrc` (`-q`).
3. An empty or missing secret stops the command. Never go on without it.
4. What only a person may do asks at `/dev/tty`, so an agent without a terminal can't do it by accident.
5. The agent's policy only grows with a test in `tests/vault.py` of what it still can't do.
6. Nothing is overwritten without asking. Every script can run twice.
7. `docs/guide.md` and `docs/guide.pt.md` change together. The skill follows the guide's steps.
8. English in the repository; Portuguese only in the `.pt.md` guide.
