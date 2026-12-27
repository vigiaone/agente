# Does this flaw affect us?

1. `vigia rastreia cve/CVE-2026-0000`: the product, the fixed versions, the sources. Read the
   vendor's own advisory too.
2. On each machine that has the product: the installed version. In distributions, compare with the
   distribution's fixed version: the fix is often there under an old number.
3. Is the vulnerable part in use? The module loaded, the option on, the port open, and to whom.
4. Answer, per machine, with the command that proves it: **affected**, **not affected** (why), or
   **could not tell** (what is missing). Never turn the third into the second.
5. If affected: the plan, with what reduces the risk today when the fix can't be applied yet.
