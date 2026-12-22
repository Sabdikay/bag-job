# Current project status

Last verified: 2026-12-22
Verified baseline commit: `4f4002b`
Active milestone: **M1 — Offline core loop**  
Active execution plan: [`sprints/week-2.md`](sprints/week-2.md)

This file is the short, evidence-based entry point for contributors and coding
agents. It describes what is present in the repository, not what a planning
document assumes is present.

## Working now

- Esc → Персонаж (Character) lets the player choose CoolGuy, Heist Robber, Dex, or Cole.
  Heist Robber uses the ten supplied clips, his own first-person sleeves and
  gloves, and a balaclava that rolls down and up with M. The choice saves locally and
  works in Test Room and Auirel. See [Heist Robber](HEIST_ROBBER.md).
- Dex uses his own movement, stance, weapon, grenade, and driver animations
  with the shared player controller. See [Dex](DEX.md).
- Cole uses his supplied animation library with the shared weapon and player
  rigs, including his own jacket, gloves, watch, and driving styles. See [Cole](COLE.md).

- Test Room and Auirel have a lower-left quick bar. Players can switch between
  weapons. Each keeps its own magazine, and the rifles and Glock keep their fire modes.
  Auirel’s street dealer sells joints and cigars for pocket cash, usable via Q.
  Slot 3 is reserved for grenades. See [Quick bar](QUICK_BAR.md).

- The [revolver](revolver_weapon.md) sits on the Test Room weapon wall and retains
  its six-chamber load when holstered or taken to Auirel. Stocked grenades use slot 4.

- The FN SCAR-H sits on the lower rifle mount in Test Room. Its FDE model has
  aligned iron sights, a 20-round magazine and a separate bolt. It accepts
  HK416 optics, muzzle devices, foregrips and side attachments. The primary
  slot preserves attachments when switching weapons.

- Arms Dealer is in Test Room's southwest aisle at `(-7, 0, 8)` with all
  17 imported animations selectable through E in a deliberate preview order.
  SetUpShop settles into ShopIdle with the case open; PackUp restores Idle.
  The Cartoon Grenades stock follows his coat panels and handoff animation.
  His cash and guitar case retain their authored bindings. He shares fitted hit
  detection, injuries, ragdoll death and whole-room restart. See
  `CHARACTER_CAST.md` for controls and verification.
- The SWAT operator stands in Test Room's northeast aisle. E previews all
  nine imported animations, with the supplied carbine following his hand
  and playing its matching visual effects during Fire and Reload.
- Bouncer 2 stands in Test Room's west aisle. E previews all six imported
  animations. In Auirel he guards the west side outside the jewelry-store
  entrance, checks his earpiece, and greets visitors. The main bouncer guards
  the east side. Both pursue and punch a reported shooter near the store.
  See `CHARACTER_CAST.md`.
- Both Auirel cruisers answer player gunfire and deploy their full crews. The
  street officer and store security join with the shared Glock-style pistol.
  See `AUIREL_POPULATION.md`.

- The Undercover Detective patrols public streets in Auirel and investigates
  nearby disturbances. He shows his badge on E and can return fire with the
  revolver after seeing the player shoot. Test Room previews all 17 supplied
  clips. See `CHARACTER_CAST.md` and `AUIREL_POPULATION.md`.

- Harold, Nina, and Victor work in the computer office next to the manager.
  Nina and Harold sit at the two existing computer desks. Nina types and
  reviews the ledger while Harold works with cash and a calculator. Victor
  works nearby on foot.
  Test Room previews all 21 supplied clips per accountant. See
  `CHARACTER_CAST.md` and `AUIREL_POPULATION.md`.

- Auirel has eighteen cast members with physical daily routines. The elder,
  jogger, office worker and courier follow street and pavement schedules with
  their imported props and activities. The elder and office worker sit on
  the original benches, and the courier carries her parcel on the east side.
  The cast also includes
  a seated cash-counting boss and security in the safe office, two bouncers
  at the entrance with a neutral welcome, two sales staff working and greeting
  in the shop, two citizens and an officer covering all public streets, and
  a dealer based in the back/shady alleys. Civilians and police avoid those
  alleys. The dealer visits the street for citizens/customers and runs into
  cover when police approach. The boss wears the mouth cigar and rarely
  visits the shop to talk with staff. Contextual gestures,
  conversations, offers and gunshot reactions use the imported animations.
  NPC faces animate their mouths during displayed speech and return
  to their original expression afterward. Text-timed private mouth/lip morphs
  preserve skin, eye motion and gestures; knockout, fleeing and death stop
  speech. Speech and eye-motion checks pass, with rendered face close-ups.
  The six-minute population check reports existing route and greeting failures
  on the enlarged Auirel map. Auirel interaction, weapon travel, furniture,
  NPC ragdoll and corpse shooting smoke checks have passed. Local paired
  ENet corpse and furniture checks also pass. Rendered placements were inspected.
  These routines are offline; see `AUIREL_POPULATION.md` for tuning and limits.

- Regular Citizen 2 is in the northwest aisle of Test Room with all nine
  imported animations available through E, including Selfie with phone and
  ShopWalk with shopping bag. She uses shared damage, injuries and round reset.

- Jewelry Salesman, Mafia Boss, Regular Citizen and Street Dealer are in Test
  Room with all 29 imported animations. Aim at one and press E to cycle clips.
  One-shot gestures return to Idle and authored props follow their animation
  tracks. Bouncer, Security Guard and Sales Assistant also expose all their
  19 clips through E, with paused previews and restored normal patrol afterward.
  Radio and ring-box visibility follow the selected pose. See `CHARACTER_CAST.md`
  for scene paths, clips and preview limits.

- The normal showroom has a walk-through eastern annex for offline guard
  combat. Two existing skins patrol, investigate and fire using muzzle
  occlusion checks. Crouched guards stand/reposition when cover blocks shots.
  Animation-to-corpse handoff restores bone segment lengths. AI, pose, death,
  annex/restart and existing NPC ragdoll smoke checks pass on the iMac 4.4.1
  fallback; both corpse captures were inspected. The standalone combat lab
  remains a regression harness. Online enemy replication and target-version
  acceptance remain unverified. See `GUARD_AI.md`.
  The annex shares a world-space navigation bake with the showroom; guards
  retain 18-second last-seen search memory and can pursue through the doorway.
  A scripted pursuit/reacquisition regression covers this route. Shared
  coplanar walls/floors were removed and room boundaries aligned.
  Guards patrol unarmed, draw over 0.6 seconds on confirmed detection and
  retain the pistol during search. Animation sampling uses one manual clock;
  grip aim no longer feeds back from the moved muzzle. Draw and grip stability
  have a dedicated regression test.

- Both F5 and the legacy `scenes/main.tscn` F6 entry point start the same playable room.
- The Godot project boots directly into playable offline Test Room at its
  authored player spawn. Lobby in the HUD or Esc settings reopens session selection.
- Sales Assistant stands in the eastern aisle of Test Room with her imported
  idle, shared humanoid hit detection, death physics and restart contract.
  Her reusable scene is `scenes/characters/sales_assistant.tscn`.
- The Bouncer character patrols the front aisle using the shared NPC controller,
  mesh-fitted hitboxes, ragdoll death and round reset. Its reusable scene is
  `scenes/characters/bouncer.tscn`; `bouncer_smoke.gd` checks the room integration.
- The gameplay showroom, legacy test room and asset lab share the calibrated
  `lighting/game_lighting.tscn` rig. Existing and later-spawned shaded models
  receive the same world lighting; the gameplay room has two reflection probes.
  All gameplay rig lights cast shadows to prevent light leaking through safe
  walls. The guard GLB has a reusable matte clothing import adjustment.
- The local player can move, look, sprint, crouch, jump, reset and interact.
- Crouching lowers the authoritative capsule, camera and damage volumes,
  bends the visible legs, slows movement and prevents standing under cover.
  Leg presentation starts from a fresh animation pose each frame and uses an
  analytic two-bone solve with forward knees and preserved foot orientation.
  Repeated walking, turning and crouching have a dedicated pose regression test.
  Camera/body now share a 0.2-second eased transition; pistol and AR-15 wrist
  IK targets are calculated after the camera moves, removing one-frame lag.
  Repeated gesture/weapon transitions are checked at 30/60/144 simulated FPS;
  see `CROUCH_TRANSITIONS.md` for evidence and verification limits.
- Unarmed sprint plays a dedicated run animation retargeted to the CoolGuy rig.
  If the run clip is unavailable, sprint uses the walk clip at a higher rate.
  Armed sprint tucks the pistol and AR-15 in first person and on the full-body
  model, with aim, fire, and reload taking priority on the owner's view.
- The offline pistol supports pickup, free aim, aiming down sights with right
  mouse, one shot per press, reload effects, and character hitbox raycasts.
- Hold C to crouch. Left click fires and right click aims while crouched.
  `crouch_fire_smoke.gd` checks the crouched trigger path.
- Pistol and AR-15 reloads show the left hand release the old magazine, draw a
  replacement from the belt and seat it before returning to the support grip.
  The revolver brings the loaded speedloader up from the same belt position.
  Both the owner and observers see the handoff. Reload cancellation
  restores the grip; `pistol_reload_smoke.gd` and `ar15_reload_smoke.gd` cover
  the sequences. The rifle lifts during reload to keep the magazine in view.
  Its shared magazine has a hollow opening, feed lips and staggered brass rounds;
  empty magazines hide the rounds until the replacement is loaded.
- The pistol uses CoolGuy's hands and sleeves in a first-person view. Both
  hands follow the weapon, and carrying the diamond or safe stows it.
- The first-person pistol and AR-15 use springs for camera lag, movement
  inertia, stride and recoil. Each weapon has its own tuning in the Inspector.
  Both weapons tuck near obstacles. The owner keeps a two-handed grip in frame,
  including in ADS. Mirrors, security cameras and peers see the hands draw the
  weapon across the chest as the elbows bend beside the ribs. The host shares the cosmetic
  pullback weight alongside aim.
- The full body uses the Blender armed walk and casts the player's shadow
  with the pistol in hand. The full-body grip follows aim. The host shares
  the drawn state, movement animation and aim with guests.
- Joint smoking has a stacking local visual effect: sustained draws add
  peripheral waviness/blur and warm color shifts, with gradual recovery.
  Cigars do not add intensity. Death and restart clear it; HUD and input remain
  usable. See `SMOKING_PROPS.md` for timing and checks.
- The F action selector includes joint and cigar smoking gestures, with
  hand/mouth placement, subtle smoke, double-tap mouth pinning and first-person
  visibility while shooting. See `SMOKING_PROPS.md` for controls and checks.
  Smoking props now ease between hand and lips with the ember pointing outward;
  the pistol and revolver use the left hand for the prop in both views,
  while the first-room officer periodically takes his cigar out and returns it using
  right-arm IK and a finger pinch. Joint/cigar smoke uses pale/dark textured wisps.
  The owner sees one smoking prop; rifles keep it at the mouth and pistols
  allow the hand/mouth toggle. Looking down in HAND state reveals the actual
  left-hand smoking grip, with a single visible prop.
  Auirel smoke now stays active across hand/camera visibility changes. Taking
  the item out produces mouth smoke; pinned draws and NPC smoking also exhale.
  Textured ash and flickering coals replace the plain tip, and player joints
  and cigars shorten over seven/ten puffs before disappearing. The host owns
  consumption and replicates progress. Auirel burn, existing smoking and
  intoxication tests and both local paired ENet smoking scenarios pass;
  desktop renders of both items and exhalations were inspected.
- The diamond can be picked up, carried physically, dropped, thrown and
  recovered if lost.
- The oversized safe has two interactable handles, collision-aware scripted
  movement, carrier separation checks and local one-/two-carrier behavior.
- The showroom safe uses the animated GLB. The front lock opens the door,
  revealing the physical diamond resting inside.
- Player hands have procedural carry presentation; the safe uses handle IK.
- Test Room has a chair, table and display case for two-handed physical
  furniture interaction. Auirel uses the same lift and drag rules. See
  [Physical furniture](PHYSICAL_FURNITURE.md).
- A cash block left of the safe can be packed by holding E: four saved loads,
  then zip, then pick up/drop/throw the physical duffel. See `CASH_PACKING.md`
  for the research, rules, verification and remaining playtest questions.
- Individual notes/small bundles use E-to-pocket collection, a personal
  replicated total and no physical carry pose. They remain unsecured and
  return on death/disconnect. Money bags have opt-in contact stabilization;
  see `LOOSE_CASH.md` for the rationale and stress checks.
- The Test Room's Lucky Sevens cabinet accepts whole-dollar pocket cash
  wagers. The host draws the three reel stops and credits the published
  payout when they settle. See [Lucky Sevens](SLOT_MACHINE.md).
- Pistol and AR-15 shots exclude their owner from fitted skin queries as well
  as physics rays, preventing self-damage when firing down at nearby corpses.
- Player and all NPC personas have bounded bullet wound/bleeding effects. NPCs
  die at zero HP or when a neck wound's 10–15 second bleed timer expires.
  Reset clears the clock and wounds. Player hit regions now follow the skeleton,
  and guard shots classify actual skin hits. Local hits produce a strong red screen-edge flash with a clear center,
  refreshed by repeat hits and cleared immediately on restart.
  See `NPC_PHYSICS.md` for host/online limits and verification.
- Officer and security-guard scenes have mesh-fitted damage regions, physical
  death poses and E-to-drag corpses. Local ENet checks cover guest corpse poses,
  host-validated dragging and restart cleanup. Their imported eye motion remains
  visible while walking and stops on death. See `NPC_PHYSICS.md`.
- Esc / Settings has a confirmed whole-room restart: cash, loot, safe, weapons
  and players reset while the network session and personal settings remain.
  Only the host can restart online. See `ROUND_RESTART.md` for tests and limits.
- Jewelry and necklace displays provide presentation-only randomized props.
- Auirel windows, cases and front-door glazing play the user-supplied spatial
  glass-break sound through the SFX bus when they shatter.
- Auirel is a separate offline walkthrough reached from the startup menu or
  Test Room's settings menu. It includes closed operable doors, breakable
  storefront panes, front door glass and jewelry cases, one carryable duffel
  worn on the player's back with simulated straps per collected ring tray, individual necklace pickup,
  and movable shop and office furniture. The supplied First Heist track loops
  through the Music bus while visiting Auirel.
- Auirel has an office worker driving a sedan around the district, plus a
  parked sedan the player can drive. Both avatars have seated steering poses.
  Ten paint colors, four hinged doors, three driving views, lights, and
  spatial car audio are available. See [Auirel driving](AUIREL_DRIVING.md).
- Six uniformed officers travel in a patrol sedan and SUV. Nearby gunfire
  can prompt a security radio call. Both cruisers approach in formation with
  lights and sirens, then their crews continue on foot. Empty police cars
  can be driven. Cars carry two rear-seat duffels, have breakable glass, and
  take body damage. Vehicle impacts can cause injury and a physical tumble.
- **Safehouse** (`scenes/levels/safehouse.tscn`, offline) is reachable from
  Test Room via Esc → Игра и Звук → Перейти в Safehouse and connects to Auirel
  through the planning office computer. It includes the garage, lounge, armory
  and crew lineup (CoolGuy, Heist Robber, Dex, Cole). See [Safehouse](SAFEHOUSE.md).
- **Zombie Night** (`scenes/levels/zombie_night.tscn`, offline) is a playable
  wave-survival mode entered from ConnectionMenu or Esc settings. It includes
  three archetypes (Walker/Runner/Brute), starter Glock 19 with flashlight (V),
  barricades, armory crate (Remington 870, medkit, ammo, frag), bio barrels,
  CC0 zombie/impact audio, Game Over and restart. Spawn caching, merged body +
  simplified shadow meshes, disabled Jolt hitbox areas on zombies, melee damage
  without player ImmediateMesh wound rebuilds and shader prewarming were added
  in `e8db8f2`.
- **Repository hygiene & licensing:** MIT `LICENSE`, `.gitattributes` (LF rules),
  GitHub Actions hygiene workflow (`.github/workflows/repo-checks.yml`), PR/issue
  templates, setup guides (`docs/setup/`), controls/weapons/tests indexes and
  removal of stray `HK416 - Character Pose.blend1` backup.
- **Bug fixes verified 2026-12-22:** `throw_duffel` (`G`) now listens on all
  input devices (`device: -1` instead of `16`) in `project.godot`; fatal NPC neck
  hits die immediately again (`defer_fatal_neck_hit = false` in
  `scripts/character_animation.gd`), and `tests/bullet_injuries_smoke.gd` passes
  for all 6 actors.
- Smoke checks exist for the greybox, diamond, safe, displays and asset lab.
  See `tests/README.md` for the full catalog of 111 smoke scripts.
- A four-peer Steam friends-lobby/listen-server shell is present. Player input,
  interactions and throws route through the host; Steam two-machine behavior
  remains unverified.

## Not implemented

- Depositing a small valuable.
- Validated safe extraction, run completion and results. Manual whole-room
  restart exists; a results-driven retry/progression flow is not implemented.
- A complete pause/settings flow.
- A verified two-machine Steam session and reconnect playtest.
- Replication of safe and small-loot carry presentation, extraction, score or run state.
- Guest firing and general replication of ammo, player health/death and weapon
  damage/wound cosmetics. NPC corpse poses are replicated separately.
- Packaged two-machine multiplayer validation.
- Stamina/endurance system (sprint is currently unlimited).
- Music volume slider, fullscreen/borderless/VSync/resolution toggles, mouse
  sensitivity slider, key rebinding UI, joypad bindings and EN/RU localization.
- `export_presets.cfg`, game icon/boot splash, Steamworks App ID (still `480`
  Spacewar), achievements and Steam Cloud saves.
- Network support in `auirel.tscn`, `safehouse.tscn` and `zombie_night.tscn`
  (currently `network_world.gd` runs only in `greybox_test_room.tscn`).
- A dedicated first-person arms viewmodel for unarmed actions and carrying.


## Known decisions and constraints

- Godot 4.7.2, typed GDScript and desktop Forward+ are the project
  target; see `decisions/ADR-002-studio-rendering.md` and `../lighting/README.md`.
  Mobile/Compatibility remain reduced-feature options. Local fallback testing
  on another engine version is not release verification.
- The multiplayer implementation uses Steam lobbies/transport with a
  host-authoritative listen server; see `steam_multiplayer.md`.
- The host must validate carry assignment, loot, extraction and results.
- Keep lobbies friends-only and do not add public matchmaking, host migration,
  weapons or economy before the private-session vertical slice is reliable.
- The repository currently permits a solo actor to move the safe at half
  speed. Changing that rule to a strict two-player requirement is a gameplay
  decision and must update the architecture and tests in the same change.

## Current risks

- M0 clean-clone verification is not recorded for all three developers.
- `scenes/greybox_test_room.tscn` is the active vertical slice; `scenes/main.tscn`
  aliases it. The old `scenes/levels/test_room.tscn` remains a non-playable room component.
- Unarmed and carry actions still use the full-body player mesh in first
  person, which can cause visual artifacts at extreme camera pitch.
- `assets/` is ~1.0 GB (`.git/` ~716 MB) with no Git LFS; ~115 MB of `.blend`
  source files still live under `assets/`.
- Unverified licenses remain noted in `docs/asset_register.md` and
  `assets/audio/glass/README.md` for user-supplied jewelry, `brilliant.glb`,
  money props and `glass_break.mp3`.
- Known failing/timed-out baseline smoke tests (to fix in dedicated PRs):
  `greybox_smoke` (2 layout/plinth checks remaining after `TestPlayer` fix),
  `safe_carry_smoke` (uses legacy `player.tscn` without `DamageHitboxes`),
  `player_body_actions_smoke` (Beretta 92FS mag grip), `aa12_smoke` /
  `ak103_smoke` (primary slot travel state), `safehouse_smoke` and
  `auirel_smoke` (headless load timeouts).
- Steam behavior remains unverified on two real accounts/machines. The local
  Catalina fallback runtime cannot certify the Godot 4.7 GDExtension.

## Before starting a task

1. Read `scope.md`, `roadmap.md`, `architecture.md` and this file.
2. Select the first unblocked item in `sprints/week-2.md`.
3. Confirm the task's dependencies and acceptance criteria against the code.
4. Implement one bounded issue and run its listed verification.
5. Update the task status and this file when repository capability changes.

## Status maintenance rule

Update this document in the same commit when a change adds or removes a
project capability, changes the active milestone, resolves a listed risk, or
changes the canonical scene/test path. Never mark multiplayer or a test as
working based only on code inspection.
