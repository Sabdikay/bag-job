# BAG JOB

Cooperative heist game made with Godot 4.

> Getting the valuables out is harder than stealing them.

**Status:** pre-production / interactive greybox. Movement, the showroom and physical diamond pickup/drop/throw exist. Depositing loot, safe carrying, extraction and multiplayer remain to be implemented.

## Prototype target

- Two-player private online co-op
- One showroom, one oversized safe, and small valuables
- Shared carrying with one meaningful route decision
- One pressure source, extraction, results, and retry

## Requirements

- Godot 4.7.2 using the Compatibility renderer
- Git LFS before committing approved large binary art or audio

## Run

Open `project.godot` and press **F5**. Use **WASD** and the mouse; **R** returns to the start. See the [greybox guide](docs/GREYBOX_TEST_ROOM.md) for dimensions, controls, and checks.

## Development map

1. [Scope](docs/scope.md) — product promise and prototype boundary
2. [Roadmap](docs/roadmap.md) — milestone order and exit criteria
3. [Architecture](docs/architecture.md) — runtime ownership and networking rules
4. [Test plan](docs/test_plan.md) — required verification
5. [Art direction](docs/art_direction.md) — visual language and asset strategy
6. [Current audit and next steps](docs/next_steps.md) — ordered work from the current build
7. [Asset lab](docs/ASSET_LAB.md) — isolated CC0 character, animation, and prop comparison scene
7. [Contributing](CONTRIBUTING.md) — branch, commit, and review workflow

The current milestone is **M0: Foundation** until all three developers pass the clean-clone smoke test. Do not begin Steam integration or four-player balancing before the offline loop and two-player ENet vertical slice are proven in repeated playtests.
