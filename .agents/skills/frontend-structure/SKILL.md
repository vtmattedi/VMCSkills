---
name: frontend-structure
description: Inspect, design, or restructure a frontend codebase with scalable feature, page, component, state, and dependency ownership. Use for frontend architecture decisions or structural refactors, not ordinary small UI changes.
---

# Frontend Structure

## Bootstrap (before using this skill)

- Resolve this installed skill's actual directory, following the skill directory's symlink/junction. Verify that its parent hierarchy is the VMCSkills checkout (`.agents/skills/<name>/SKILL.md`); never run scripts from the target project or guess a checkout path.
- With shell access, run `bash <checkout>/scripts/check.sh` on Linux/macOS or `& '<checkout>/scripts/check.ps1'` in Windows PowerShell (substitute the actual path). Run once per invocation, before reading references or performing task work. The shared script caches checks for 15 minutes and can fast-forward the trusted VMCSkills checkout and relink skills automatically; it does not modify the target project.
- Inspect the `VMC_BOOTSTRAP status=...` result. On `updated`, tell the user briefly. On `current` or `cached-current`, continue silently. On any other status, missing script, failure, or unavailable shell, disclose that freshness or installation could not be assured; do not improvise an update, request elevated permissions, or claim the latest version. If busy, wait for the other invocation to finish or continue only after confirming the skill files are stable.
- After the check, read this skill's current on-disk `SKILL.md` and applicable references again (including on a cache hit, since another invocation may have updated the checkout). Do not recursively run the bootstrap. If the skill was removed or the checkout cannot be resolved, use the previously loaded instructions only if still available and safe, and explicitly disclose the limitation. Honor explicit no-network/no-write requests by skipping the bootstrap; review mode never edits the target project.

## Purpose and defaults

Make frontend code easier to grow, modify, and test by choosing clear ownership and dependency direction. Default priority: **scale**; change strategy: **restructure** when justified. Do not mechanically recreate another project's structure. Read [presets and decisions](references/presets.md); presets are starting points, not mandatory outcomes.

## Permission and discovery

For reviews, passes, architecture assessments and plans, **report without modifying code**. Implement only when clearly requested/authorized. Before proposing changes:
1. Inspect relevant repository `AGENTS.md`, ADRs and contracts, routes, components, feature modules, state/data-access code, tests, build configuration, and source layout.
2. Infer framework/runtime, application purpose, scale, collaboration, SSR/SPA needs, navigation, state and data sources, deployment, and accepted conventions.
3. Identify concrete ownership and dependency problems. Look for evidence contradicting an initial recommendation.
4. Propose a preset or hybrid, explaining why it fits and what it deliberately omits.
5. Ask only if a material unresolved product or architecture choice changes the plan. Otherwise use an explicit assumption and proceed with the requested report.

## Review depth and restructure gate

- **Architecture survey** (default for broad exploratory requests): map frontends, routes, features, dependencies and risks from representative files. Disclose inspected samples and unreviewed scope; do not assert a complete file-by-file review.
- **Complete scoped audit** (when asked for all files or thorough review of a specified frontend scope): inventory and inspect every source file in that scope; answer the four file-quality questions for each, and provide a coverage matrix. Batch large audits and mark unfinished work explicitly.
- Review/plan remains read-only at either depth; only explicit implementation permission allows edits.
- Every proposed move/split/merge needs a **KEEP / RESTRUCTURE / DEFER** decision based on expected benefit, effort, regression/security risk, reversibility and verification. Preserve good boundaries even under restructure-first defaults.
- Treat secret display, authentication step-up, pending mutation replay, local/session storage, and user-facing recovery as high-consequence behavioral contracts. Propose tests before changing them.

## Preset choices

- **Minimal:** small SPA, embedded UI, utility. Pages, components, and focused API/helpers; no feature-layer ceremony.
- **Feature/workflow:** business app with independent domains, multi-screen flows and involved local state. Feature owns screens, workflow hooks, domain helpers and resource API; shared presentation is independent.
- **Dashboard/console:** infrastructure/admin interfaces, navigation shell and operational views; group complex capabilities into owned modules; keep trivial screens flat.
- **Content-driven:** portfolio, static/documentation sites; pages, layouts, content, and shared presentation; avoid domain/application scaffolding.
- **Hybrid:** combine on evidence (e.g. an operational dashboard with feature-owned deployment editor).

## Structural decisions

Choose boundaries by who changes the code together, not by a universal folder diagram. Assess:
- Feature and screen ownership; composition versus presentational primitives; whether shared utilities depend on business features.
- Routing, URL state, server-state cache, ephemeral UI state, durable drafts, async write and recovery ownership.
- Typed API boundaries, validation, authorization assumptions, errors and stale-request handling; backend remains authoritative for permissions/invariants.
- Cross-feature imports, cycles, barrel files and abstractions; avoid creating a generalized CRUD controller for unrelated workflows.
- Styling ownership, design tokens, responsive/accessibility behavior, loading/empty/error/retry states.
- Testability of user journeys and recovery, not merely component snapshots.

**Do not globally prescribe** React, TanStack Query, Redux, React Hook Form, Tailwind, SSR, CSS Modules or shadcn. Retain an existing suitable tool; propose dependencies only for evidenced needs.

## Required code-quality checks

For every affected source file: (1) does each significant piece belong here? (2) is the file separated enough? (3) can a maintainer understand and change it? (4) is a concise explanation of necessary complexity missing or redundant? A long file is not automatically a bad file. Consult project-local code quality conventions where present; `code-quality` can provide a full audit but is not a dependency.

## Output and execution

Produce a current ownership map; declared review depth and exact inspected scope; selected/hybrid preset and alternatives; evidence-backed findings and explicit healthy boundaries to KEEP. For each proposed change include effort, benefit, risk, reversibility and verification coverage; provide a target tree/import boundaries and migration sequence only where justified. Surveys report sample coverage and unreviewed scope; complete audits include per-file Q1–Q4 and an honest completion status.

During authorized implementation, migrate in cohesive slices, keep public contracts and behavior stable unless changes were requested, update tests and architectural documentation, run project checks, and repeat the four file questions on changes. Never claim a verification step ran if it did not.
