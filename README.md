# VMCSkills

Reusable, adaptable skills for coding agents. The initial suite helps organize existing codebases without forcing every repository into the same architecture.

## Skills

| Skill | Purpose |
| --- | --- |
| [clear-writing](.agents/skills/clear-writing/SKILL.md) | Review, draft, and rewrite natural, accurate text without unsupported hype, filler, or loss of author voice |
| [adversarial-review](.agents/skills/adversarial-review/SKILL.md) | Stress-test decisions, assumptions, and alternatives with evidence-calibrated verdicts |
| [code-quality](.agents/skills/code-quality/SKILL.md) | Review source files for ownership, cohesion, maintainability, and necessary comments; plan and verify refactors |
| [frontend-structure](.agents/skills/frontend-structure/SKILL.md) | Select and evolve frontend ownership, component, state, and dependency boundaries |
| [backend-structure](.agents/skills/backend-structure/SKILL.md) | Select and evolve backend module, persistence, orchestration, and transport boundaries |
| [vmcskills-update](.agents/skills/vmcskills-update/SKILL.md) | Safely synchronize the installed skill repository and verify Codex/Claude links |

## Philosophy

**Defaults:** optimize for scalability and recommend structural improvement. These are decision priorities, not permission to edit files or a requirement to add architectural layers.

- Inspect real implementation, documentation, tests, contracts, and repository instructions before prescribing structure.
- Favor cohesive ownership, clear dependency direction, explicit behavior and testable boundaries.
- Prefer significant restructuring when evidenced, but avoid splitting by file length alone or introducing speculative abstractions.
- Keep decisions adaptive to language, application type, scale, and existing accepted architecture.
- Report facts separately from inference; disclose uninspected files and unexecuted verification.
- A review or audit is read-only; implement only when explicitly requested or authorized.
- Choose a **survey** for broad discovery or a **complete scoped audit** for file-by-file coverage; never claim a sample covers the whole repository.
- Explain **benefit, effort, regression risk, and verification** for every proposed restructure. A justified `KEEP` is a successful outcome.

## Using the skills

Each skill is self-contained under `.agents/skills/<name>/`, with a short `SKILL.md` entrypoint and supporting references. Install or copy the desired directory into the agent's supported skills location, or read the skill instructions directly. In a repository, local `AGENTS.md`, ADRs, and contracts govern project-specific decisions; surface conflicts instead of silently overriding them.

Examples of requests:
- "Use clear-writing to rewrite this README, keeping all technical claims and its original voice."
- "Use adversarial-review to challenge the proposed authentication flow; identify what would change your recommendation."
- "Use code-quality to audit this repository; account for every source file."
- "Use frontend-structure to propose a scalable reorganization; report first."
- "Use backend-structure to restructure the deployment subsystem in small verified steps."


## Review depths and risk decisions

Two independent decisions control how the **engineering structure and code-quality skills** run. The writing and adversarial-review skills have their own modes and permission boundaries:

| Dimension | Options | Meaning |
| --- | --- | --- |
| **Depth** | Architecture survey | Map subsystems, sample representative files, identify hotspots, and disclose what was not read. Useful as a first pass over a large repository. |
| **Depth** | Complete scoped audit | Inventory and read **every source file in the specified scope**; answer code-quality Q1–Q4 per file, with a coverage matrix. Batch the work if needed, and mark incomplete coverage honestly. |
| **Action** | Review / plan / improve | A review or plan is read-only; `improve` requires explicit authorization to edit. |

Default to **architecture survey for broad exploratory requests**. Select **complete scoped audit** when asked to review every file, perform a full audit, or audit a defined module comprehensively. The user can override either depth. A survey is never a completed file-level audit.

All structural recommendations must justify their **expected scalability/maintainability benefit**, **implementation effort**, **regression/security risk**, **reversibility**, and **test coverage**. High-risk changes without suitable regression checks should be flagged for preparation rather than automatically implemented. Existing well-owned code should be explicitly preserved, even with `optimization=scale` and `change strategy=restructure`.

Example focused pilot:

```text
$code-quality Complete scoped audit of mw-web-admin/src/preferences and
mw-web-admin/src/pages/Control. Answer Q1–Q4 for every in-scope file,
identify KEEP decisions, and rank restructuring opportunities by benefit,
cost, and regression risk. Review only; do not edit.
```

For an initial survey of a large monorepo, request `architecture survey` explicitly and follow up with a scoped audit of the most promising subsystem.

## Install for Codex and Claude Code

Keep **one Git clone** as the source of truth. The included scripts link every directory containing a `SKILL.md` from `.agents/skills/` into both agents' user-level skill directories; they never overwrite an existing destination. **Each agent can then use these skills across all projects.**

| Agent | Personal skill location | Invocation |
| --- | --- | --- |
| Codex CLI / IDE | `~/.agents/skills/<skill>/SKILL.md` | `$code-quality` |
| Claude Code | `~/.claude/skills/<skill>/SKILL.md` | `/code-quality` |

**Windows (PowerShell):**

```powershell
$dev = Join-Path $HOME 'dev'
New-Item -ItemType Directory -Force $dev | Out-Null
$repo = Join-Path $dev 'VMCSkills'
git clone --branch feat/engineering-skills-v1 https://github.com/vtmattedi/VMCSkills.git $repo
& (Join-Path $repo 'scripts/install.ps1')
```

**Kubuntu / Linux (Bash):**

```bash
mkdir -p ~/dev
git clone --branch feat/engineering-skills-v1 https://github.com/vtmattedi/VMCSkills.git ~/dev/VMCSkills
bash ~/dev/VMCSkills/scripts/install.sh
```

These clone commands intentionally use the current **preview branch** because the skills are not yet merged to `main`. After release, switch the clone to `main` once and follow only that stable branch:

```bash
git -C ~/dev/VMCSkills switch main
git -C ~/dev/VMCSkills pull --ff-only
```

On Windows, use `git -C $repo switch main` and `git -C $repo pull --ff-only`. Do not switch before the skills have been merged to `main`. If the clone already exists, **do not clone again**: run the relevant install script from it.

## Update the installed skills

Invoke `$vmcskills-update` in Codex or `/vmcskills-update` in Claude Code and ask to synchronize the VMCSkills checkout. The skill invokes the platform-specific update script after inspecting the local setup.

You can also update directly:

**PowerShell:**

```powershell
& (Join-Path $repo 'scripts/update.ps1')
```

**Bash:**

```bash
bash ~/dev/VMCSkills/scripts/update.sh
```

The updater pulls **only the currently checked-out branch's upstream**, using fast-forward-only Git behavior. It refuses dirty working trees, detached HEADs, and missing upstreams. It then reruns the installation script so newly added skills are linked; existing links remain. It will **not** discard edits, force-reset history, switch branches or replace unrelated skill directories. If the source repository's checkout is customized, review it before enabling automatic updates.

### Invocation-triggered automatic updates

Ordinary VMCSkills run a shared bootstrap before task work. It checks the official GitHub repository's selected channel (stable `main` or the explicit preview `feat/engineering-skills-v1`) and automatically fast-forwards clean checkouts that are strictly behind. It re-runs the installer, then the agent rereads the on-disk skill. The bootstrap never edits the target project. Arbitrary branches, forks, missing/mismatched upstreams, detached HEADs, dirty or diverged checkouts are skipped.

Remote results are cached for 900 seconds per checkout, mode, channel, remote and HEAD, including offline results. A changed HEAD invalidates a cache hit. A per-checkout lock serializes bootstrap invocations; if interrupted and a lock remains, remove it manually only after confirming no bootstrap is running. Failed link installation is retried on the next automatic invocation. The cache and lock live in Git metadata, not tracked files.

To check immediately without merging or relinking:

```bash
bash ~/dev/VMCSkills/scripts/check.sh --check-only --force
```

```powershell
& (Join-Path $repo 'scripts/check.ps1') -CheckOnly -Force
```

Check-only refreshes Git metadata and its own cache, not HEAD or working-tree files. The explicit updater bypasses the invocation cache. Agent shell permissions and support for rereading instructions are prerequisites; offline or blocked checks are reported and local instructions remain available. Do not run the bootstrap if the user prohibits networking or writes.

No scheduled or background task is installed. The automatic update happens only on skill invocation. Use the stable branch for reviewed release updates; preview changes may be less tested. Restart or refresh the agent if a new skill does not appear.

If installation reports an existing directory conflict, inspect it and resolve the naming conflict manually. Do not delete a directory merely to make the installation succeed.

See [OpenAI's skill-format guidance](https://developers.openai.com/plugins/build/skills) and [Claude Code's skills documentation](https://code.claude.com/docs/en/skills) for their current discovery conventions.

## Validation

See [validation scenarios](docs/validation.md). The first version is documentation-driven. The instructions have not yet been exercised end-to-end against all reference repositories.

## Status

**v0.1 draft**, on a feature branch. No automatic quality score should be interpreted as proof of correctness.
