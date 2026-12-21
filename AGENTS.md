# VMCSkills development instructions

This repository publishes reusable instructions, not a single application architecture.

- Every skill has a focused `SKILL.md` with YAML frontmatter (`name`, `description`) and optional `references/`.
- Avoid coupling skills by file references: each skill must remain usable on its own. For installed skills, use the common checkout-level bootstrap before task work; retain a disclosed local-only fallback for standalone copies. New skills must include the bootstrap.
- Give concrete steps, output contracts, stopping conditions, verification guidance and permission boundaries.
- Default preferences: scalability and structural improvement. Preserve accepted repository constraints and evaluate actual trade-offs.
- Do not turn examples from tripleA-work, Stackport, or MW Identity into universal requirements.
- Review-mode invocations never edit the target repository; an implementation must include behavior checks.
- Keep prose concise and avoid contradictory MUST rules or unstated prerequisites.
- Survey mode is allowed to sample and must disclose unreviewed scope; complete scoped audits must actually inspect all in-scope files and answer Q1–Q4, even when processed in batches.
- Recommend a restructure only when anticipated benefits justify implementation effort, regression risk, and available verification. Explicitly protect healthy boundaries and security-critical invariants.
- When modifying a skill, review `docs/validation.md` and consider the counterexamples.
