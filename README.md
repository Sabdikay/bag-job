# BAG JOB

Cooperative heist game made with Godot 4.

> Getting the valuables out is harder than stealing them.

**Status:** pre-production / interactive greybox. Movement, the showroom,
physical diamond pickup/drop/throw, and the first character cast are present.
Depositing loot and extraction remain to be implemented. Safe carrying and a
friends-only Steam listen-server shell are present but still need repeated
two-machine playtests.

## Prototype target

- Two-player private online co-op
- One showroom, one oversized safe, and small valuables
- Shared carrying with one meaningful route decision
- One pressure source, extraction, results, and retry

## Requirements

- Godot 4.7.2 with the Forward+ renderer on desktop (see [ADR-002](docs/decisions/ADR-002-studio-rendering.md))
- Git LFS before committing approved large binary art or audio
- Steam running for online sessions; separate accounts for multi-machine tests

## Run in Godot

1. Open Godot 4.7.2.
2. Click **Import** in the Project Manager.
3. Select this repository's `project.godot` file.
4. Click **Import & Edit**.
5. Press **F5** to run the configured greybox scene.

Click inside the game window to capture the mouse. The playable character is
the CoolGuy model. The first-person camera is active during the running game;
the editor viewport may show the character from another angle.

Controls:

- **WASD** — move
- **Mouse** — look
- **Shift** — sprint
- **Ctrl** — crouch
- **Space** — jump
- **E** — interact with the diamond or another interactable
- **E on a loose note/small cash bundle** — pocket it without occupying your hands; pocket cash is not yet secured
- **Hold E** — pack the cash block left of the safe; finish zipping, then press E on the duffel to take it
- **R** — reset the player
- **Esc** — open the settings/menu; **Игра → Начать заново** resets the room (host only online)
- **Left click** — recapture the mouse, or throw carried loot

## Current character cast

The playable player is a `CharacterBody3D` in
`scenes/player/test_player.tscn`. Its controller is
`scripts/test_player.gd`. It uses the imported CoolGuy model's idle and walk
animations. Holding **Shift** while moving increases movement speed. Unarmed
sprinting plays a dedicated run cycle. The animated full body continues to cast
the player's shadow.
When the player interacts, the controller adds a procedural reach and grip
layer to the imported skeleton. It uses the CoolGuy rig's existing arm, hand,
thumb, index, middle, ring and little-finger bones; no replacement character
or external animation pack is required.

The imported runtime assets are grouped under `assets/characters/`:

- `cool_guy/character.glb`
- `officer/police_officer.glb`
- `security_guard/security_guard.glb`
- `security_guard/security_radio.glb`

The Officer and Security Guard are reusable scenes in
`scenes/characters/`. They are placed near the entrance and safe in the
greybox room. The guard starts with the original `IdleRadio` animation, and
the other imported animations remain available for future behavior.
Officer, Security Guard, and the player also expose head, torso, and legs
damage hitboxes on weapon collision layer 2 for future shooting tests.

## Run

Open `project.godot` and press **F5**. Use **WASD** and the mouse; **R** returns to the start. See the [greybox guide](docs/GREYBOX_TEST_ROOM.md) for dimensions, controls, and checks.

In offline Test Room, choose **Esc → Игра и Звук → Перейти в Safehouse**. The planning computer starts the Auirel walkthrough with your current loadout. See the [Safehouse guide](docs/SAFEHOUSE.md).

## Development map

1. [Scope](docs/scope.md) — product promise and prototype boundary
2. [Roadmap](docs/roadmap.md) — milestone order and exit criteria
3. [Current status](docs/current_status.md) — verified capabilities, gaps, risks, and active sprint
4. [Week 2 sprint](docs/sprints/week-2.md) — executable backlog and acceptance criteria
5. [Architecture](docs/architecture.md) — runtime ownership and networking rules
6. [Test plan](docs/test_plan.md) — required verification
7. [Art direction](docs/art_direction.md) — visual language and asset strategy
8. [Historical audit](docs/next_steps.md) — earlier baseline and rationale
9. [Asset lab](docs/ASSET_LAB.md) — isolated CC0 character, animation, and prop comparison scene
10. [Contributing](CONTRIBUTING.md) — branch, commit, and review workflow
11. [Steam multiplayer](docs/steam_multiplayer.md) — session architecture and two-machine test
12. [Setup guides](docs/setup/README.md) — clone, Godot, GodotSteam, tests and troubleshooting

The active milestone is **M1: Offline core loop** while the three-developer M0
clean-clone evidence remains open. Steam integration is an early foundation,
not proof that multiplayer is complete; keep four-player balancing behind a
verified private-session vertical slice.

## License

This project is licensed under the [MIT License](LICENSE). Third-party addons
and assets retain their respective licenses as documented in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and under `assets/third_party/`.
