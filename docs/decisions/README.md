# Architecture Decision Records (ADRs)

Per [`agents/rules/AGENTS.md`](../../agents/rules/AGENTS.md), decisions in
`docs/decisions/` are treated as accepted architecture. Add a new ADR before
reversing a recorded decision.

## Recorded decisions

| ADR | Title | Status | Date |
|---|---|---|---|
| [ADR-001](ADR-001-host-authority.md) | Host-authoritative prototype | Accepted | 2026-10-31 |
| [ADR-002](ADR-002-studio-rendering.md) | Forward+ studio rendering | Accepted | 2026-11-11 |

## ADR template

Copy this template into `docs/decisions/ADR-NNN-short-title.md`:

```markdown
# ADR-NNN: Short title

- Status: Proposed | Accepted | Superseded by ADR-XXX
- Date: YYYY-MM-DD

## Context

What problem or constraint prompted this decision?

## Decision

What approach are we adopting?

## Consequences

- Trade-offs, limitations, and follow-up requirements.
```
