# Starting the room again

Open **Esc → Игра и Звук → Начать раунд заново**.
Confirm to reset the whole room. Cancel keeps the current attempt intact.
The separate settings-defaults button still resets preferences only. In the
loaded offline room, restart also works while the connection overlay remains
open or Steam initialization failed; it closes that overlay and resumes offline.

Offline, the local player can restart. Online, only the host can restart for
everyone; guests see a disabled button and an explanation. Restart keeps the
same network connection, lobby and peer identities. It is available during a
running session, including when the player is dead. Audio preferences and key
bindings survive.

## Auirel

The same menu action reloads the offline district and returns to its spawn,
including after player death. It restores $1,000 in pocket cash, fresh weapon
stands, uncollected jewelry, intact glass, closed doors, NPCs, and traffic.
The restart clears carried inventory and any active police response. Personal
settings and the return destination for Test Room travel are preserved.

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/auirel_restart_smoke.gd
```

The test checks menu cancellation and repeated confirmed restarts with a dead
player, a damaged district, and a pending police report.

## Reset contract

- Authored `Props` are reconstructed: the safe closes and returns to its start,
  loose valuables return, cash checkpoints clear, and an empty locked duffel
  replaces the packed/held/thrown one. Root-level NPCs implement the
  `reset_for_round` contract, restoring authored transforms, health, death and
  knockout state, collision, patrol state, and presentation.
  Wound meshes are detached and freed, and pending knockout recovery from a
  previous round is ignored. Authored local NPC transforms are converted through
  the live world's transform; global transforms are never read from the off-tree
  template.
- Players release loot and handles, return to assigned spawns, recover health
  and collision, stand upright, and clear carry, crouch, aim, recoil and gestures.
- Equipped weapons return to stands. Their old impacts, tracers and casings
  are removed. Fresh weapons have their original configuration and ammo.
- New input waits for held buttons to be released. Requests carry the round
  generation, so delayed movement, interaction, throw, player reset and gesture
  messages from a previous generation cannot affect a new one.
- R retains its individual player-reset/reload meaning. It does not replenish
  cash or restart everyone.

`RoundRestarter` rebuilds only the current scene's `Props` branch from an
unentered scene instance and applies the `reset_for_round` contract to
root-level NPCs using their authored transforms. It does not reload the network
root or run a second session's `_ready`. Players remain stable network entities.
`NetworkWorld`
owns the host-only reliable restart command, a monotonically increasing
generation within the session, and rebinding prop replication. The restart
runs deferred, outside input/physics callbacks. Duplicate clicks while queued
are ignored. A newly joined client receives the current generation from its
host; the generation can be lower when joining a different session.

Future mutable gameplay props should remain composed under `Props` or add an
explicit restart contract. Decorative randomizers draw a fresh layout when
their branch is rebuilt; as before, those decorations have no shared loot
rules. This prototype reset is not an implementation of extraction, scoring,
results or run progression.

## Verification

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/round_restart_smoke.gd
```

This checks confirmation/cancel, five repeated resets with packed cash,
equipped weapons, held bags, displaced/open safe, dead/crouched players,
preserved settings/transport and stable node counts. It also attempts real
cash packing again after each restart.
The NPC checks create actual head-wound meshes on both characters, displace
both, kill the guard, and verify restored spawns, health, collision and removal
of every wound across five rounds. NPC patrol processing is paused only in this
test so movement after respawn cannot obscure the spawn-position assertion.

Two terminals, in this order:

```sh
godot --headless --path . --script res://tests/round_restart_network_smoke.gd -- --restart-host
godot --headless --path . --script res://tests/round_restart_network_smoke.gd -- --restart-client
```

Uses local ENet port 17944. The guest packs cash, host restarts twice without
disconnecting, guest sees fresh cash/restored spawn, the guest button is
disabled, and the host rejects old-generation input. This is a real two-process
check, not proof of Steam behavior.

On two packaged Godot 4.7.2 builds/accounts, host a Steam friends lobby and
repeat five rounds: pack partway, restart; finish and hold the duffel, restart;
carry/open the safe, restart; equip/fire/reload, restart; have a guest die,
restart. Both players must see empty cash, closed safe, fresh weapon stands,
cleared grips and restored spawns. Verify the guest cannot restart, settings
persist, and joining after a restart still permits movement and interactions.
Record transport, machines, revision and outcome in `playtest_log.md`.
Also shoot both NPCs in the head/body, displace or kill them, and restart.
Check on both machines that the officer and guard return to their authored
positions with no injury marks, restored collision and resumed patrols.

NPC reset fix verification (Godot 4.7.2, 2026-11-11): the extended five-round
offline test passed, including actual wound mesh removal and stale knockout
timer cancellation. The existing two-process ENet host/client restart tests
both passed. This is not a two-machine Steam visual verification. Headless
editor import exited 0 without script/import errors; its sandboxed run reported
macOS certificate access and external editor-settings save errors.

Local verification on 2026-11-10 used the Catalina-compatible Godot 4.4.1
preview. Headless import, the five-cycle restart test, both real ENet restart
processes, cash checks and the crouch pose regression passed. The network test
also started its client with a stale previous-session generation of 99 and
verified registration restores the new host's generation. Graphical inspection
covered the menu, confirmation and a successful accepted restart.
Some fast headless exits retain the previously recorded `PagedAllocator`
cleanup diagnostic. Steam/two-machine and target 4.7.2 checks remain open.

NPC physics extension (2026-11-11): restart also stops physical-bone simulation,
clears guest corpse pose overrides, removes corpse interaction collision and
releases any active drag before restoring the NPC. `npc_ragdoll_smoke.gd`
checks death/reset in the same frame; `npc_ragdoll_network_smoke.gd` checks a
shared restart during guest dragging and rejection of old pose snapshots.
See `NPC_PHYSICS.md` for usage and packaged validation steps.
