# Art direction: chunky physical heist

## Target

BAG JOB should feel tactile, readable, slightly grimy, and funny under pressure. The target is stylized low-poly rather than realism: bold silhouettes, simple materials, exaggerated valuable objects, physical hands and tools, and environments that remain readable during co-op chaos.

The reference games are useful for principles, not for copying assets or presentation:

- **Meltdown Crew:** dangerous physical work, industrial controls, strong role readability, analogue equipment.
- **How to Fish:** chunky first-person objects, comic physical interactions, simple environments supporting an absurd loop.
- **Sumalia:** dirty first-person atmosphere, piracy/heist fantasy, tactile props and close spaces.

## Visual rules

- Use one metre as one Godot unit and keep props believable beside a 1.8 m character.
- Prefer flat or lightly faceted geometry with deliberate silhouettes over tiny surface detail.
- Use a restrained shared palette: charcoal, dirty cream, oxidized green, warning amber, and extraction mint.
- Reserve saturated colour for interaction, danger, team identity, valuables, and route guidance.
- Use baked or painted broad wear; avoid noisy photorealistic PBR next to flat-colour assets.
- Keep collision simpler than render meshes and author carry handles to exact gameplay dimensions.
- Do not enable full PSX wobble/dither until a playtest proves it helps the identity without hurting readability.

## Asset strategy

Make the safe, carry handles, doorways, player hands, and signature valuables ourselves because their shape communicates gameplay. Use licensed packs for secondary props, modular backstage spaces, clutter, placeholder characters, and non-signature audio.

Before production use, every external asset needs an entry in `docs/asset_register.md`, a stored license file, consistent naming, verified scale/origin, and an in-engine compatibility review. Do not mix multiple packs merely because they are free.

## Prototype art test

Build one 10–15 second screenshot-ready route: extraction bay → showroom doorway → hero safe. Test one character family and one environment family in neutral lighting. The team then chooses or rejects the direction before importing a large library.
