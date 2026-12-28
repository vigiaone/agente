# agente

Everything an agent needs to work with [Vigia](https://vigia.one), ready to use: its SSH keys, a vault,
its access to machines and clusters, the reader of Vigia's APIs, and the directory where it keeps the
rules, the plans and the memory.

> **The goal of Vigia is to be used by an agent, through the API.** The agent reads what needs
> attention, writes the plan, you approve it, and it carries the plan out on your machines.

The guide: **[English](docs/guide.md)** · **[Português](docs/guide.pt.md)**

## Contents

- [Start here](#start-here)
- [What is here](#what-is-here)
- [Who does what](#who-does-what)
- [What you need](#what-you-need)
- [Testing and security](#testing-and-security)
- [License](#license)

## Start here

No Vigia yet? Install it first, with [instala](https://gitlab.gutocarvalho.net/open/vigia/instala).

```sh
git clone https://gitlab.gutocarvalho.net/open/vigia/agente.git && cd agente
```

Open your agent in this directory and ask:

> Follow `skills/vigia-agent-setup/SKILL.md` and prepare this machine.

It looks at what you already have, proposes what is missing and goes one step at a time. Any agent that
reads files and runs commands will do. If yours has skills, copy or link `skills/vigia-agent-setup` to
its skills directory. To do it by hand, follow the guide.

## What is here

| Path | What it is |
|---|---|
| [`docs/guide.md`](docs/guide.md) | the whole guide, step by step, and what to ask the agent |
| [`skills/vigia-agent-setup`](skills/vigia-agent-setup/SKILL.md) | the skill that sets all of this up |
| [`ssh/`](ssh) | makes the agent's keys (Ed25519 and post-quantum), installs them, and the `~/.ssh/config` template |
| [`vault/`](vault) | OpenBao with Docker Compose: start, configure, back up, restore |
| [`kubernetes/`](kubernetes) | an account that reads the cluster but not its Secrets, and kubeconfigs that end by themselves |
| [`workdir/`](workdir) | the work directory: rules, inventory, plan template, runbooks, memory |
| `bin/secret` | the vault on the command line |
| `bin/vigia` | reads the modules' APIs and hands in drafts to Registra |
| `bin/check` | is everything ready? It only reads |

If your agent speaks MCP, [mcp](https://gitlab.gutocarvalho.net/open/vigia/mcp) gives it the central panel and the modules as tools.

## Who does what

| Only you, in your own terminal | The agent |
|---|---|
| choose the SSH key's passphrase, and unlock the key for some hours | uses the unlocked key |
| open the vault, store secrets, allow the reading for some hours | uses the secrets it may read, without showing them |
| approve plans, publish rounds | reads, plans, carries out what was approved, writes drafts |

The vault makes part of this true by itself: the agent's token reads only the agent's secrets, writes
nothing and ends in at most 12 hours. The rest depends on the rules in
[`workdir/AGENTS.md`](workdir/AGENTS.md) and on the access you give it: an agent with full `sudo` can do
anything on that machine, whatever the rules say.

## What you need

macOS or Linux with `bash`, `ssh`, `curl` and `jq`. Docker, for the vault; without it, use a vault you
already have (`VIGIA_SECRET_CMD`, in the guide). `kubectl`, if you have clusters.

What the scripts write stays in `~/.config/vigia-agent` and `~/.ssh`.

## Testing and security

The pipeline looks for secrets in the whole history, runs ShellCheck and tests `bin/vigia`, `bin/check`
and the documents' links. With Docker, `tests/vault.py` makes a vault from zero, tries what the agent
must not be able to do, restarts it and restores a backup into an empty one; `tests/ssh.sh` uses the keys
on throwaway servers; `tests/kubernetes.sh` uses the account in a throwaway cluster.

- The vault answers only on `127.0.0.1` and needs two of your three keys after every restart. It is
  made for one work machine, not to serve a network.
- A secret given to a program is in that program's hands: `bin/secret run` keeps it off the screen, not
  away from the program.
- While the vault is unlocked, any program running as your user can read the agent's secrets. Use a
  separate machine or user for the agent if that is a problem for you.

Found a security problem? Write to contato@gutocarvalho.net, not in a public issue.

## License

[MIT](LICENSE). OpenBao is a separate project, under the MPL 2.0.
