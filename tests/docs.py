#!/usr/bin/env python3
"""Every file the documents mention exists, and both languages of the guide have the same shape."""
import os, re, sys
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
bad = []
for doc in ["README.md", "AGENTS.md", "docs/guide.md", "docs/guide.pt.md", "skills/vigia-agent-setup/SKILL.md"]:
    text = open(doc).read()
    for link in re.findall(r"\]\((?!https?:|#)([^)#]+)", text):
        if not os.path.exists(os.path.join(os.path.dirname(doc), link)): bad.append(f"{doc}: {link}")
    for path in re.findall(r"(?<![\w./~-])((?:bin|vault|ssh|kubernetes|workdir|tests|skills|docs)/[\w./-]*[\w])", text):
        if not os.path.exists(path): bad.append(f"{doc}: {path}")
shape = lambda f: [len(m) for m in re.findall(r"^(#+) ", open(f).read(), re.M)] + [open(f).read().count("```"), open(f).read().count("\n|")]
if shape("docs/guide.md") != shape("docs/guide.pt.md"): bad.append(f"the guides differ: {shape('docs/guide.md')} {shape('docs/guide.pt.md')}")
print("\n".join(bad) or "docs ok"); sys.exit(bool(bad))
