# Cash packing: research and playable experiment

Date: 2026-11-10. Status: prototype, awaiting team playtest.

## What we are testing

Turn a square block of cash into a physical sports duffel with a short held
interaction. The existing bag inside the safe is unchanged. This cache sits
on its own plinth immediately left of the safe in the showroom.

The design follows the project promise: getting the valuables out is harder
than stealing them. Packing prepares a transportable object; it does not
award money, extract loot, or finish the run.

## Comparison and evidence

This is a focused desk study of four references, not measured playtesting or
reverse engineering of their implementations. Observations and our design
inferences are separated. Exact interaction times below are our tuning, not
competitor timings.

| Reference | Evidence from the source | Design inference for BAG JOB |
| --- | --- | --- |
| PAYDAY 3 | Starbreeze describes visible first-person money-taking actions, a carry-focused skill line, and rewards based on extracting baggable loot. | Communicate taking cash in the world and keep packing distinct from securing loot. A timer alone would undersell the action. |
| GTA Online / Cayo Perico | Rockstar describes secondary targets and the need to locate/access them; the support article distinguishes primary and secondary target values. | A nearby optional cash cache can be a separate activity from opening the safe. Do not copy a full capacity/value optimization inventory into this slice. |
| R.E.P.O. | The developer's Steam page emphasizes physical valuables, careful handling, transport and extraction with teammates. | The result should remain a physical bag that can be dropped and thrown. Avoid disappearing cash into an abstract counter. |
| Lethal Company | The developer describes collecting valuables, transporting them back before danger increases, and coordinating roles. | Preserve an opportunity to stop work and help someone. Do not trap the camera or require a non-interruptible cutscene. |

Sources, accessed 2026-11-10:

- [PAYDAY 3 Update 1.0.2](https://www.paydaythegame.com/news/payday3/2023/11/update-1-0-2/), sections First Person Animations, Transporter Skill Line, and Infamy for each heist completed.
- [Rockstar: The Cayo Perico Heist Tips and Tricks](https://www.rockstargames.com/newswire/article/51974aa3aa1427/the-cayo-perico-heist-tips-and-tricks). Search-indexed text was accessible; the full article body was not readable in this research environment. Do not infer exact bag capacities or interaction rules from it.
- [Rockstar support: Cayo Perico primary and secondary target values](https://support.rockstargames.com/en-US/articles/5thsAPbPa8BlWxSYJsGh65/rare-primary-targets-not-appearing-for-the-cayo-perico-heist-finale-in-grand-theft-auto-online).
- [R.E.P.O. developer description](https://store.steampowered.com/app/3241660/REPO/).
- [Lethal Company developer description](https://store.steampowered.com/app/1966720/Lethal_Company/).

These references do not establish that our combination is unique across the
market or best in all circumstances. It is the selected hypothesis for our
current physical-carry prototype.

## Selected loop: pack, zip, carry

1. Approach the cash with empty hands and aim at the block or plinth.
2. Hold E. Four layers of bundled notes transfer into the open duffel.
3. Each completed load is a checkpoint visible in both the stack and HUD.
4. Keep holding for the short final zipper stage.
5. Release E, aim at the duffel and press E to pick it up. LMB throws it.

Baseline tuning: four 1.0-second loads plus a 0.8-second zip, approximately
4.8 seconds of continuous work. Physics tick rounding may add a few frames.
The actor must remain within 2.5 m of the working area, with a clear view.
The block uses existing banknote models in a 3-by-3-by-4 arrangement. The
duffel is original prototype geometry built from Godot meshes: fabric body,
webbing straps, handles, opening and zipper rails. No downloaded asset or
new dependency is introduced.

Release E, look away, walk out of reach, open a menu, lose focus, die, reset,
or disconnect: work stops. Completed loads remain packed; only the current
load or unfinished zip resets. Cash moving during that uncommitted load
returns to the stack. This is intentional checkpoint feedback, not loss of
previously packed cash.

One actor packs a given cache at a time. Another actor may resume it after
release, death or disconnect. Two simultaneous holders cannot speed up work
or create a second bag. Teammates can work elsewhere; there is no invented
co-op speed multiplier to balance yet.

The bag already exists in the scene, locked and frozen. Sealing unlocks its
existing physical carry behavior. There is no spawn-on-complete race, automatic
pickup, or held-key pickup/drop loop. A new press is required to take it.

## Why this version

An uninterrupted timer that restarts all work makes small interruptions
expensive. Continuous fractional preservation makes the activity easy to
cheese with brief button taps and is harder to read in the scene. Four
checkpoints give both an understandable cost to interruption and visible
saved progress. The zipper gives the bag a clear transition to transport.

An automatic pocket counter would remove the carry decision. A large
inventory/capacity simulation would add UI and balance questions before
extraction exists. A rhythm minigame or random cash spills would add failure
modes without a demonstrated need. These remain alternatives to evaluate,
not features shipped in this change.

## Runtime ownership

- `CashPackingStation` owns the checkpoint state, exclusive operator,
  completion and cancellation. Only the host advances work using its physics
  delta; clients never supply progress, money values or elapsed work time.
- Player input adds a held-interact bit to the existing host input route.
  Every tick validates current ray hit, reach, empty hands and actor state.
  Held input expires after 350 ms without updates. Disconnect uses a weak
  operator reference and station timeout.
- `PackedCashBag` gates the existing `CarryableLoot` pickup and physics until
  sealing. The bag is not a second inventory system.
- Presentation reads host state. The HUD has five stages: four loads and
  zip. Notes travel into the opening, the stack shrinks and the bag fills.
  Packer identity/progress/sealed state and bag transforms are replicated.
- Current protocol is `bag-job-w2-v7`: packing intent, restart generation and
  pocket-cash replication are part of the session contract.
  All participants need this version.

## Checks and how to test

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/cash_packing_smoke.gd
```

The rule test exercises the actual player's ray and input route, interruption,
checkpoints, range, stale input, exclusive ownership, handover, disconnect,
sealing, duplicate completion, physical pickup/throw and explicit cache reset.

Two terminals, local ENet host and client:

```sh
godot --headless --path . --script res://tests/cash_packing_network_smoke.gd -- --packing-host
godot --headless --path . --script res://tests/cash_packing_network_smoke.gd -- --packing-client
```

The guest sends real RPC input, the host packs and preserves checkpoints,
the guest observes replication and requests pickup; the host validates it.
Port 17943 must be available. This verifies local transport, not Steam.

For a packaged two-machine check, both friends use the same revision and
Godot 4.7.2 build. Host a friends lobby, join, and have the guest pack the
left-of-safe cash. Verify both see each checkpoint and cancellation. Attempt
simultaneous work, disconnect the packer mid-load and resume as host. Rejoin
after sealing: the late guest should see one sealed bag and an empty stack.
Take/drop/throw the bag and compare positions. Record machines, transport,
revision and outcome in `playtest_log.md`. Steam remains unverified until
this is done.

For a repeat, use Esc / Settings → Игра → Начать заново and confirm. This
restarts the whole room; online, the host does this for everyone. R retains
its existing player-reset meaning. See `ROUND_RESTART.md`.

Verification performed on the local macOS fallback, Godot 4.4.1, in an
isolated preview copy; the repository still targets 4.7.2:

- Headless editor import completed successfully.
- Cash packing smoke passed, including zip cancellation and reset while held.
- Two ENet processes passed packing, cancellation replication and guest pickup.
- Crouch pose regression and session configuration smoke passed.
- Graphical captures were inspected before packing, mid-pack and after sealing;
  the HUD was corrected after inspection. The plinth leaves clearance beside
  the safe's left handle.
- The broader diamond smoke retained its previously observed fallback failure
  at `Lost diamond recovers inside the moved safe`; its pickup/drop/throw,
  lock and door obstruction checks passed. That failure is not declared fixed.
- Some short headless tests emit a `PagedAllocator ... BucketMediumE` cleanup
  diagnostic after reporting their assertions, with exit code 0. The graphical
  capture and the two-process test did not emit it. The cause is unresolved;
  this is not a clean Godot 4.7.2 release certification. Steam initialization
  also reports unavailable when Steam is not running during ENet checks.

## Limits and next decision

The first version uses world-space note movement and bag animation. A bespoke
first-person scooping/zip animation, recorded rustle/zip audio, currency values,
extraction scoring, partial bag removal, a hold/toggle accessibility setting,
and a general inventory are not implemented. In particular, this does not
resolve the separate full-body first-person arms decision in W2-007.

Ask new testers to pack and take it without instructions. Record whether they
understand saved checkpoints, discover the zipper and recognize that the
bag still needs carrying. Test five interruptions and two simultaneous
players. If repeated packing feels like waiting, shorten the loads before
adding a minigame. Keep the experiment only if it improves the carry loop;
do not delay deposit/extraction/results to polish it indefinitely.
