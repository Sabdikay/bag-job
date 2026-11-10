# Loose cash and money-bag contacts

Date: 2026-11-10. Prototype decision, pending team playtest.

## Selected interaction

An individual note or small banded bundle is pocket loot: aim and press E.
The host validates reach, sight, alive/free-hand state and that nobody already
collected it. The player briefly acknowledges with the right hand; the item
does not occupy the physical carry slot and cannot be thrown as a tiny rigid
body. The HUD shows personal pocket cash and explicitly marks it NOT SECURED.

The large cash block still uses held packing, zipper and physical duffel
transport. The existing safe bag also remains physical. These are deliberately
different activities: small cash is a quick detour, while a bag is a transport
commitment. Keeping one banded note floating between two hands made the size
and cost of those activities indistinguishable.

Current example values are $100 per note and $1,000 per small bundle, exposed
on their scenes. They are prototype amounts, not a balanced economy, spending
currency or extraction score. Deposit/payout progression is still unimplemented.

## Research and rationale

- [Starbreeze's PAYDAY 3 Update 1.0.2](https://www.paydaythegame.com/news/payday3/2023/11/update-1-0-2/)
  explicitly distinguishes loose cash from baggable loot in extraction reward
  calculations. Its animation section also emphasizes showing money being
  taken. This supports separating small pickup feedback from carrying a bag;
  it does not prescribe our exact rules or numeric values.
- [The community Payday loot reference](https://payday.fandom.com/wiki/Loot)
  describes small loose valuables as quick pickups. This is a secondary
  gameplay reference, not official implementation documentation.
- Our existing carry loop remains the reason to keep the duffel physical.
  Replacing every kind of cash with an instant score would remove the activity
  the prototype is trying to validate. One-hand permanent carrying would keep
  needless pickup/drop/throw steps for every note. A broad inventory system
  is unnecessary to test this distinction.

The selected design is a fit hypothesis, not a claim of market-wide uniqueness
or proof that it is the best solution for every game.

## Ownership and recovery

`LooseCashPickup` is an Area3D, not a thin physics body. It stays at its authored
location until collected; its collision is for interaction queries only.
`collector_peer_id` hides it and removes its interaction layer. The host is
the only writer of collection state and the player's replicated `pocket_cash`.
Repeated requests or another actor cannot credit the same source again.

On death or disconnect, unsecured pocket cash is returned to its original
sources and the player's total is cleared. Whole-room restart also clears
the total and rebuilds fresh sources. R remains a position reset/reload and
does not duplicate or replenish pocket cash. No money is considered extracted
by any of these transitions.

## Physics diagnosis and bounded fix

The previous small-money scenes used boxes only 0.012 m and 0.03 m thick,
simulated as freely rotating RigidBody3D objects. Their two-handed spring was
the same one used for a bag. Removing that simulation is part of the pocket
interaction decision; there is no longer a throwable paper object to tunnel
or shake inside the floor.

The showroom floor is already a 0.4 m solid box. It was not replaced or made
thicker. For the remaining physical money bags, stress tests additionally
reproduced partial high-speed/rotational penetration despite CCD. Their
opt-in `stabilize_contacts` path now:

1. Sweeps the full held collision shape toward the carry target and removes
   inward spring drive at existing contacts.
2. Bounds the upcoming physics-step travel with room for rotating corners.
3. Resolves small existing overlaps inside `_integrate_forces`, with bounded
   friction when ground depenetration bypasses normal solver friction.
4. Allows a supported low-speed bag to sleep after 0.3 s, preventing persistent
   contact oscillation. Impacts/pickup can wake it again.

This is enabled on the money bag and packed duffel only. The diamond retains
its existing free-body behavior. It is an arcade-loot safeguard, not an
attempt at exact cloth or banknote simulation. No global physics settings,
physics-tick rate or floor coordinates are hard-coded into the correction.

Technical references:

- [Godot physics troubleshooting](https://docs.godotengine.org/en/stable/tutorials/physics/troubleshooting_physics_issues.html)
  covers small/fast-object precision and CCD limits.
- [PhysicsDirectSpaceState3D](https://docs.godotengine.org/en/4.4/classes/class_physicsdirectspacestate3d.html)
  defines shape sweeps and overlapping-shape contact pairs. Sweeps alone do
  not recover a shape already intersecting another surface.

## Checks and practical limits

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/loose_cash_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/loot_floor_stress.gd
```

The cash test covers normal E interaction, exactly-once credit, free carry slot,
hidden source, reach, death/disconnect recovery and collecting again after
restart. The floor test drops both bag types 32 times at varied rotations and
velocities, checks collision bottom and settled speed, deliberately puts a
held target below the floor, then throws downward. It is a synthetic stress
test, not proof against every possible pile, moving safe or network latency.

Two terminals for real ENet collection/replication/disconnect checks:

```sh
godot --headless --path . --script res://tests/loose_cash_network_smoke.gd -- --loose-host
godot --headless --path . --script res://tests/loose_cash_network_smoke.gd -- --loose-client
```

Port 17945 must be free. The client requests a note twice; the host credits it
once, the client sees its pocket total and the hidden source, and disconnect
restores the source on the host. Steam and target Godot 4.7.2 still require
packaged two-machine verification. Local checks use the 4.4.1 fallback.

Local results on 2026-11-10: loose-cash rules and the real ENet host/client
flow passed. The 32-drop stress passed with the lowest collision bottom about
2 mm below the support plane (contact tolerance) and zero final measured speed.
Packing and the repeated whole-room restart regression passed. Graphical
inspection verified the prompt, pocket counter, disappearing source and free
hands. The broader diamond test retains its previously documented failure at
`Lost diamond recovers inside the moved safe`; its pickup/drop/throw and wall
checks passed. Some rapid headless exits retain the earlier PagedAllocator
cleanup diagnostic; this is not certification of the target 4.7.2 build.

On two machines, collect the same note simultaneously, verify both see one
winner, disconnect that winner, then collect the returned note. Restart and
verify both totals clear. Drop/throw each bag repeatedly onto the floor,
against walls and beside the safe, including crouched maximum-down look.
Report any persistent jitter with bag type, action and location.
