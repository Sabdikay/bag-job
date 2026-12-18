# BAG JOB documentation index

## Core planning & architecture

- [Scope](scope.md) — product promise and prototype boundary
- [Roadmap](roadmap.md) — milestone order and exit criteria
- [Current status](current_status.md) — verified capabilities, gaps, and risks
- [Week 2 sprint](sprints/week-2.md) — active executable backlog
- [Architecture](architecture.md) — runtime ownership and networking rules
- [Test plan](test_plan.md) — required verification per change type
- [Steam multiplayer](steam_multiplayer.md) — session architecture and two-machine test
- [Art direction](art_direction.md) — visual language and asset strategy
- [Asset register](asset_register.md) — tracked third-party and generated assets
- [Open asset catalog](open_asset_catalog.md) — CC0 asset references
- [Playtest log](playtest_log.md) — session recording template
- [Next steps (historical audit)](next_steps.md) — earlier baseline and rationale
- [Future implementation audit](future_implementation_audit.md) — audit notes for upcoming work

## Setup

- [Setup guides](setup/README.md) — cloning, Git LFS, Godot 4.7.2, GodotSteam, tests, asset scripts, and troubleshooting

## Levels & environments

- [Greybox test room](GREYBOX_TEST_ROOM.md) — showroom layout, controls, and checks
- [Safehouse](SAFEHOUSE.md) — safehouse hub and planning computer
- [Asset lab](ASSET_LAB.md) — isolated character, animation, and prop comparison
- [Auirel driving](AUIREL_DRIVING.md) — vehicle entry and district loop controls
- [Auirel population](AUIREL_POPULATION.md) — street cast routines and police dispatch

## Characters & NPCs

- [Character cast](CHARACTER_CAST.md) — NPC cast previews and test room placements
- [Heist Robber](HEIST_ROBBER.md) — animations, first-person sleeves, and balaclava
- [Dex](DEX.md) — character animations and vehicle styles
- [Cole](COLE.md) — character animations and visual details
- [NPC physics](NPC_PHYSICS.md) — ragdolls, hitboxes, and physical interactions
- [Guard AI](GUARD_AI.md) — offline guard annex and cover firing

## Weapons & combat

- [AA-12](aa12.md) — shotgun setup and verification
- [MP5](mp5.md) — submachine gun setup and verification
- [Pistol weapon](pistol_weapon.md) — Beretta 92FS, Colt M1911, and Glock details
- [Remington 870](remington_870.md) — pump shotgun setup and verification
- [Revolver weapon](revolver_weapon.md) — six-chamber revolver on the Test Room wall
- [Vector SMG](vector_smg.md) — KRISS Vector setup and verification
- [Weapon armor](weapon_armor.md) — armor profiles and damage checks
- [Grenades](GRENADES.md) — frag, flash, and smoke grenades

## Gameplay systems

- [Cash packing](CASH_PACKING.md) — cash block packing and duffel unlock
- [Loose cash](LOOSE_CASH.md) — pocket collection and bag physics
- [Jewelry stand](JEWELRY_STAND.md) — showroom jewelry display interactions
- [Necklace display](NECKLACE_DISPLAY.md) — necklace display prop and pickup
- [Quick bar](QUICK_BAR.md) — weapon and item slot switching
- [Crouch transitions](CROUCH_TRANSITIONS.md) — crouch pose and transition behavior
- [Footsteps](FOOTSTEPS.md) — surface-aware footstep audio
- [Physical furniture](PHYSICAL_FURNITURE.md) — interactive physics props
- [Round restart](ROUND_RESTART.md) — whole-room reset and generation handling
- [Slot machine](SLOT_MACHINE.md) — interactive slot machine prop
- [Smoking props](SMOKING_PROPS.md) — joints, cigars, and smoke emitters

## Decisions (ADRs)

- [ADR-001: Host-authoritative prototype](decisions/ADR-001-host-authority.md)
- [ADR-002: Forward+ studio rendering](decisions/ADR-002-studio-rendering.md)
