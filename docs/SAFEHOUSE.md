# Safehouse

In offline Test Room, choose **Esc → Игра и Звук → Перейти в Safehouse**.
Use **Вернуться в Test Room** in the same menu to go back. The existing travel
inventory carries over both ways.

For direct launch, open `scenes/levels/safehouse.tscn` and press **F6**, or run
the scene from the project root.

```text
godot --path . res://scenes/levels/safehouse.tscn
```

The offline level occupies a converted workshop. The garage extends 2.6 m
beyond the original rear wall. It connects to the lounge and the armory, and
the planning office is accessible through the armory. Test Room is the
default **F5** scene.

- **Garage** — the sedan sits in the larger rear bay in front of a fixed
  shutter. Walk around the parking bay to reach the lounge and armory.
  CoolGuy, Heist Robber, Dex, and Cole stand along the wall between the
  lounge and armory approaches, under the lit height chart. The display
  uses the playable models posed with their hands at their waists.
- **Armory** — empty racks use the same mount layouts as Test Room.
  Press **T** to customize a weapon you brought with you.
- **Lounge** — the TV and room light switch independently. The empty can
  follows the coffee table until picked up with **E**.
- **Planning office** — use the computer and choose **Отправиться** to travel
  to Auirel. The board shows the storefront and both entrances.
  Use **Esc → Игра и Звук → Вернуться в Safehouse** in Auirel.
  Weapons, modules, ammunition, and the existing travel inventory go both ways.

The night environment and room scenes live under
`scenes/levels/safehouse*`. Safehouse uses localized shadowed lights and
Forward+ volumetric fog on medium and high shadow quality.

`safehouse_v2` starts on entry and loops throughout the Safehouse on the
`Music` bus. Spatial ambience runs on `SafehouseAmbience`, routed through `SFX`.

## Verification

```text
godot --headless --editor --path . --import --quit
godot --headless --path . --script res://tests/safehouse_smoke.gd
```

The smoke check covers the crew lineup, player routes around the sedan and through both
doorways, the fixed shutter, the empty armory, ambience, lounge interactions,
and menu travel between Test Room, Safehouse, and Auirel.

Lighting reference [Night In The Hideout Garage](https://user-1159854.artstation.com/projects/GvgYEz).
Architecture reference [Safe House](https://emranbayati.artstation.com/projects/g2an6Z).
