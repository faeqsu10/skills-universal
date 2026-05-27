# skills-universal

> Empirical verification of the **"single master + bidirectional symlinks"** pattern for sharing AI agent skills between **Claude Code** and **Codex** — with a documented gap in [`vercel-labs/skills`](https://github.com/vercel-labs/skills) v1.5.7 that the experiment uncovered.

---

## TL;DR

| Question | Answer |
|---|---|
| Can a single SKILL.md be shared by Claude Code AND Codex? | **Yes** — via symlinks from each agent's directory to a canonical master. |
| Does it produce identical output? | **Yes, byte-for-byte** (SVG SHA256 match across both agents). |
| Does `npx skills add --agent codex -g` automatically wire Codex? | **No (in v1.5.7).** It updates `~/.agents/skills/` but does NOT create the symlink at `~/.codex/skills/` that Codex actually reads. Manual `ln -s` is still required. |

---

## Why this matters

Vercel's [`skills`](https://github.com/vercel-labs/skills) CLI promises a universal package manager for AI agent skills, listing Codex as a first-class supported target with an explicit Global Path mapping to `~/.codex/skills/`.

In practice, running `npx skills add <repo> --skill <name> -a codex -g -y` writes the master copy to `~/.agents/skills/<name>/` and records it in `~/.agents/.skill-lock.json`, but **never creates the symlink at `~/.codex/skills/<name>`** — which is the only directory Codex actually scans. The skill remains invisible to Codex.

The workaround is trivial (`ln -s`), but the gap is undocumented and silent. This repo captures the observation with a fully reproducible procedure so others can verify and so the issue can be reported upstream.

---

## The shared-skill pattern (what works)

```
                      ~/.agents/skills/<skill-name>/    (master, real files)
                            ▲                    ▲
                            │                    │
                       symlink               symlink
                            │                    │
                ~/.claude/skills/<name>  ~/.codex/skills/<name>
                            │                    │
                       Claude Code             Codex
                       (auto-scans)         (auto-scans)
```

- Both agents auto-scan their own `~/.<agent>/skills/` directory.
- Both agents follow symlinks transparently — to them, the skill *appears* to be in their own directory.
- The master is the single source of truth: edit it once, both agents see the change instantly.
- The pattern works for **any** number of agents that follow the `~/.<agent>/skills/` convention.

See [`docs/flow-diagram.svg`](docs/flow-diagram.svg) for a rendered visualization (output from the experiment itself — Claude and Codex both produced this exact SVG from the same source, proving they execute the same `render.mjs`).

---

## Reproducing the experiment

Prerequisites: a working Claude Code install and a working Codex CLI install.

### 1. Install the test skill normally (this is the "stuck" state)

```bash
# This installs the master and links Claude — but NOT Codex (the bug we're documenting)
npx skills add imxv/pretty-mermaid-skills --skill pretty-mermaid -g -y
```

Verify:
```bash
ls -la ~/.claude/skills/pretty-mermaid   # → symlink to ~/.agents/skills/pretty-mermaid (works)
ls -la ~/.codex/skills/pretty-mermaid    # → "No such file or directory" (the gap)
```

### 2. Apply the manual workaround

```bash
ln -s ~/.agents/skills/pretty-mermaid ~/.codex/skills/pretty-mermaid
```

### 3. Render the same diagram from both agents

In Claude Code:
> Render `docs/flow-diagram.mmd` with the pretty-mermaid skill, tokyo-night theme, output to `/tmp/claude-out.svg` and `/tmp/claude-out.txt` (ascii).

In a terminal:
```bash
codex exec --skip-git-repo-check "Render docs/flow-diagram.mmd with the pretty-mermaid skill, tokyo-night theme, output to /tmp/codex-out.svg and /tmp/codex-out.txt (ascii)."
```

### 4. Compare

```bash
sha256sum /tmp/claude-out.svg /tmp/codex-out.svg
# Should be byte-identical — proving both agents called the same master render.mjs.
```

See [`PROCEDURE.md`](PROCEDURE.md) for the full Korean procedure with all expected outputs.

---

## Repo contents

| Path | Purpose |
|---|---|
| `README.md` | This file — English overview |
| `PROCEDURE.md` | Step-by-step Korean reproduction guide |
| `docs/findings.md` | Detailed findings (Korean) — full breakdown of the v1.5.7 gap and ASCII locale issue |
| `docs/flow-diagram.mmd` | Mermaid source for the architecture diagram |
| `docs/flow-diagram.svg` | Rendered diagram (output from the experiment) |
| `docs/claude-output.{svg,txt}` | Renders produced by Claude Code |
| `docs/codex-output.{svg,txt}` | Renders produced by Codex |
| `scripts/skill-link.sh` | Helper script: link/unlink/sync/list/check skills between a master dir and multiple agent dirs |
| `samples/hello-test/SKILL.md` | Minimal dummy skill used for the isolated phase-1 verification |

---

## Key findings (verified 2026-05-27)

1. **SVG outputs are bit-identical** — `sha256: 84f9a2d115bbe721476bb485e2408bcb9c33b4bcb6b6d64604ec9fb5428d1c28` from both agents. Same master `render.mjs`, same options, same result.
2. **ASCII outputs differ in glyphs but not in meaning** — Claude (host environment with UTF-8 locale) outputs `┌─┐ │ └─┘ ▼`, Codex (sandboxed exec with simplified locale) outputs `+--+ | +--+ v`. Same nodes, same arrows, ASCII fallback only.
3. **Master edits propagate instantly** — `echo ... >> ~/.agents/skills/.../SKILL.md` is visible from both `~/.claude/skills/.../SKILL.md` and `~/.codex/skills/.../SKILL.md` to the exact second.
4. **vercel/skills v1.5.7 does not honor `-a codex -g`** in the way its README's Supported Agents table suggests. The agent is recognized in the lock file but no symlink is created at `~/.codex/skills/`.

---

## Recommended operations (as of 2026-05-27)

```bash
# Install a new skill so BOTH Claude Code and Codex see it:
npx skills add <owner>/<repo> --skill <name> -g -y                                 # Claude is auto-linked
ln -s ~/.agents/skills/<name> ~/.codex/skills/<name>                               # Codex requires manual fallback

# Expose all existing master skills to Codex in one shot:
for skill in ~/.agents/skills/*/; do
  name=$(basename "$skill")
  [ -e ~/.codex/skills/$name ] || ln -s "$skill" ~/.codex/skills/$name
done
```

---

## Related

- [`vercel-labs/skills`](https://github.com/vercel-labs/skills) — the upstream CLI
- [`imxv/Pretty-mermaid-skills`](https://github.com/imxv/Pretty-mermaid-skills) — the skill used as the test subject
- Anthropic Agent Skills spec (SKILL.md frontmatter format) — followed by both Claude Code and Codex

## License

MIT
