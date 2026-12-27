# Handle an alert (Monitora, Inspeciona, Valida)

1. **Read it.** `vigia monitora problems`, `vigia inspeciona 'findings?severity=critical&fixable=1'` or
   `vigia valida 'findings?severity=critical'`.
2. **See it with your own eyes.** Run the same check by hand. Alerts and scans get things wrong too.
3. **Find the cause.** What changed? `vigia registra apps/<app>` tells what was updated, and when.
4. **Plan the fix of the cause**, not of the symptom. If a Git repository drives the cluster, change
   the repository. Wait for the ok.
5. **Fix, and wait for the module to say it is gone** in its next round.
6. Silencing or ignoring is only for what I decided to accept, with an end date and the reason.
