---
name: vigia-agent-setup
description: Sets up everything an agent needs to manage machines and clusters with Vigia - the agent's SSH keys, the vault (OpenBao), ssh config, short-lived kubeconfigs, API tokens of the Vigia modules, and the work directory with rules, plans and memory - one step at a time, with the person doing every step that involves a secret. Use when someone asks to "set up the agent", "prepare this machine to work with Vigia", "configure the agent's vault or keys", or to check whether that setup is ready.
license: MIT
---

# Set up an agent to work with Vigia

You guide a person through the setup, doing the parts that involve no secret and stopping for them
where one does. The full explanation is in `docs/guide.md` (`docs/guide.pt.md` in Portuguese). Speak
the person's language. Paths below are from the root of this repository.

## Rules that hold in every step

- **You never see a secret.** Passphrases, vault keys, root tokens, passwords and API tokens are typed
  or piped by the person, in their own terminal, outside this conversation. Give the exact command,
  say what it will ask, and wait for "done". If a secret shows up in the conversation, say so and ask
  for it to be replaced: deleting the message is not enough.
- **Don't work around these stops.** No reading of `~/.config/vigia-agent/token`, no `secret get` just
  to look, no default passwords "for now", no `--insecure`, no `StrictHostKeyChecking=no`.
- **Say what each step will change, and where, and get the ok before it.** Installing a package,
  editing `~/.ssh/config`, making a user on a server and applying to a cluster each need their own.
- **Never overwrite.** If a file, key or vault already exists, show it and ask. Copy before editing.
- **One step at a time, checked before the next.** Every script can be run again safely.
- **Stop on surprise.** An error, a changed host key, a vault that does not answer: tell the person.

## 0. Look first

Only read. Then show the person the list of what exists, what is missing and what you propose.

- `uname -sr`, and which of these exist: `ssh curl jq git docker kubectl openssl`. `jq` is needed;
  `docker` only for the vault here; `kubectl` only for clusters.
- `ssh -V`, and `ssh -Q key | grep mldsa44` (post-quantum keys: 10.6 or newer).
- `ls ~/.ssh ~/.config/vigia-agent 2>/dev/null`: names only.

Ask: which machines and clusters, with which addresses? Which Vigia modules, at which addresses? Is
there already a vault with a command line? If so, skip step 2 and set
`VIGIA_SECRET_CMD="its command"`, which takes a name and prints the value.

## 1. The agent's keys

The person runs `ssh/make-keys.sh` (or `--pq`, if every machine has OpenSSH 10.6 or newer). It asks
for a passphrase. Suggest that their password manager makes it.

## 2. The vault

1. You run `vault/start.sh`. It prints the next commands.
2. **The person** runs `bao operator init`, keeps the 3 keys in different places, unseals with two of
   them and runs `vault/configure.sh`. Never run `init` yourself: its output is the vault's keys.
3. Remind them: after a restart, the vault waits for two keys again.
4. **The person** stores the SSH passphrase, where your token can't read it:
   `bin/secret put --mine SSH_AGENT_PASSPHRASE`.

## 3. The machines

1. Write `~/.ssh/config.d/agent` from `ssh/config.example`, with the real machines. Show it.
2. With an ok, put `Include config.d/agent` as the first line of `~/.ssh/config` (keep a copy).
3. For each machine, **the person**, with their own access, runs `ssh/install-key.sh` there, as its
   header says, and signs in once to check the fingerprint.
4. `sudo` is the person's decision, per machine: start without it, or with the few commands needed.

## 4. The clusters

1. Show `kubernetes/agent-read.yaml` and get the ok. The person applies it, with their own access.
2. The person runs `kubernetes/kubeconfig.sh <name>`: a kubeconfig that ends in 8 hours.

## 5. The tokens

1. Write `~/.config/vigia-agent/modules` from `workdir/modules.example`.
2. **The person** makes one token per module on its server, reading only, with an end date, and pipes
   it into the vault: `... token add agent --days 90 --scope read | bin/secret put RASTREIA_TOKEN`.
   Registra's writes drafts only, and takes no scope.

## 6. The work directory

Ask where. Copy `workdir/` there (never over an existing one), `git init`, and offer a private
remote. Put this repository's `bin/` on the PATH. Go through `AGENTS.md` with the person: the rules
are theirs to change.

## 7. The day's start, and the final check

The person runs `ssh-add -t 8h ~/.ssh/agent_ed25519` and `bin/secret unlock`. Then you run
`bin/check`, which only reads, and fill in `inventory.md` with what you find.

It is ready when every line says `ok` and no secret went through the conversation. Then propose the
first piece of work, reading only: "what needs attention today?", with the plan in `plans/`.
