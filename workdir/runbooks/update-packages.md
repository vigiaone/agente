# Update a machine's packages (Debian, Ubuntu)

1. **Read.** `vigia atualiza updates` and `vigia rastreia 'findings?open=1'`: what is behind and what
   is a security fix. On the machine: `apt list --upgradable`.
2. **Plan.** Which machines, in what order (fewest people first), whether the kernel or the database
   changes, whether anything will restart. Wait for the ok.
3. **Backup.** Make it, or check that last night's is there and opens.
4. **Update one machine.** `sudo apt-get update && sudo apt-get upgrade`. Read what it says about
   changed configuration files: keep ours, and compare.
5. **Check.** The service answers, `systemctl --failed` is empty, `/var/run/reboot-required` does not
   exist. If it exists, ask before restarting.
6. **Next machine**, only then.
7. **Record.** The round as a draft in Registra, and what surprised you in `memory/`.
