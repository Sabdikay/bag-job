# ADR-002: Forward+ studio rendering

- Status: Accepted (explicitly requested by the project owner)
- Date: 2026-11-11

## Context

The stylised glTF characters and props were previewed in Blender Cycles with
soft studio lighting, environment reflections and AgX. The previous
Compatibility default cannot provide the requested SSAO and SSIL treatment.

## Decision

Use Forward+ on desktop, retaining Godot 4.7.2 as the project engine version.
Use 4x MSAA plus FXAA, reusable studio environments and a presentation-only
light rig. Mobile and Compatibility remain reduced-feature rendering options.
This supersedes the previous Compatibility-only rendering policy; networking
and gameplay decisions are unchanged.

## Consequences

- Forward+ requires stronger graphics hardware; profile on the target Windows
  PCs before making a performance claim.
- Following the owner's request to apply the look throughout the game, the
  existing gameplay showroom, legacy room and asset lab share the calibrated
  `game_lighting.tscn`. Future authored levels can replace its studio lights
  deliberately, retaining the environment and room reflections.
- Cycles reference matching is approximate: directional lights and a procedural
  sky do not reproduce rectangular area-light reflections or path-traced GI.
- See `lighting/README.md` for presets, renderer limitations and validation.
