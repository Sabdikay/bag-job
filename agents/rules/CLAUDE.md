# CLAUDE.md

Behavioral guidelines to reduce common LLM coding mistakes. For BAG JOB's project-specific Godot rules, read `AGENTS.md` and `docs/scope.md` before making changes.

These guidelines bias toward caution over speed. For trivial tasks, use judgment.

## 1. Think Before Coding

Don't assume. Don't hide confusion. Surface tradeoffs.

Before implementing:

- State assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them instead of choosing silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop, name the ambiguity, and ask.

## 2. Simplicity First

Write the minimum code that solves the problem. Nothing speculative.

- Do not add features beyond what was requested.
- Do not create abstractions for single-use code.
- Do not add flexibility or configurability that was not requested.
- Do not add error handling for impossible scenarios.
- If 200 lines could be 50, rewrite it.

Ask: would a senior engineer consider this overcomplicated? If yes, simplify.

## 3. Surgical Changes

Touch only what is required. Clean up only the effects of your own changes.

When editing existing code:

- Do not improve adjacent code, comments, or formatting.
- Do not refactor code that is not broken.
- Match the existing style.
- Mention unrelated dead code instead of deleting it.
- Remove imports, variables, and functions made unused by your changes.

Every changed line should trace directly to the requested task.

## 4. Goal-Driven Execution

Define success criteria and loop until they are verified.

- Adding validation means testing invalid inputs and making those tests pass.
- Fixing a bug means reproducing it with a test and making that test pass.
- Refactoring means ensuring tests pass before and after.

For multi-step work, state a brief plan and the verification for every step.

## BAG JOB project rules

- Use Godot 4.7.2 and typed GDScript.
- Keep multiplayer host-authoritative and use ENet initially.
- Do not add addons or dependencies without approval.
- Run Godot headless import and relevant tests when the installed environment supports them.
- Report exact verification results and remaining risks.

Adapted for this project from the MIT-licensed [andrej-karpathy-skills](https://github.com/multica-ai/andrej-karpathy-skills) guidelines.
