# ADR-001: Host-authoritative prototype

- Status: Accepted
- Date: 2026-10-31

## Context

BAG JOB depends on two players manipulating shared valuables and an oversized safe. Conflicting ownership or client-trusted rewards would make the core loop unreliable and easy to desynchronize.

## Decision

Use a host-authoritative model over ENet for the prototype. Clients send input or interaction intent. The host validates and publishes loot, carrying, damage, extraction, score, and run-state changes.

## Consequences

- The prototype can ship without dedicated-server infrastructure.
- Host advantage and host loss remain accepted prototype limitations.
- Gameplay rules need one authoritative implementation rather than separate client and server copies.
- Multiplayer tests must include invalid requests, latency, and disconnects.
- Steam transport is evaluated only after the ENet vertical slice is reliable.
