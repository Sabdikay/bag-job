"""Export the compact 2x scope for the Bag Job HK416 viewmodel."""

from math import cos, sin, tau
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from attachment_mesh import cylinder, export_housing, loft, material, panel, point


bpy.ops.wm.read_factory_settings(use_empty=True)
CENTER = 2.48
shell = material("Scope graphite", (.043, .047, .051), .47, .54)
mount = material("Mount phosphate", (.032, .036, .041), .58, .50)
recess = material("Black rims and grooves", (.012, .015, .018), .15, .66)
steel = material("Fastener edge", (.073, .078, .082), .64, .42)


def section(depth, radius, knurled=False):
    ring = []
    for i in range(64):
        angle = i * tau / 64
        r = radius - .07 if knurled and i % 4 in (0, 3) else radius
        ring.append(point(r * cos(angle), CENTER + r * sin(angle), depth))
    return ring


loft("Scope tube", [section(*station) for station in (
    (3.70, .95, True), (3.58, 1.04, True), (3.22, 1.04, True), (3.12, .97),
    (2.70, .96), (2.48, .99), (2.36, 1.08), (.71, 1.08), (.44, .97),
    (.13, 1.04), (-1.48, 1.04), (-1.70, .92), (-2.02, .92),
    (-2.14, 1.00), (-3.59, 1.00), (-3.70, .94),
    (-3.70, .80), (-3.35, .78), (-2.55, .78), (-1.55, .75),
    (1.50, .75), (3.30, .77), (3.70, .81),
)], shell, loop=True, smooth=True)

for name, z in (("Objective rim", -3.33), ("Ocular rim", 3.34)):
    loft(name, [section(z + .08, .80), section(z - .09, .80),
                section(z - .09, .75), section(z + .08, .75)], recess, loop=True, smooth=True)

panel("Rail clamp", [(-1.68, -.045), (-1.76, .18), (-1.60, .52),
                     (1.02, .52), (1.16, .35), (1.16, -.045)], 1.10, mount, .10)
panel("Raised saddle", [(-1.62, .49), (-1.44, 1.09), (-1.14, 1.63),
                        (.61, 1.57), (1.08, .92), (1.03, .49)], .87, shell, .12)
panel("Clamp separation", [(-1.68, .284), (-1.63, .34), (1.08, .34), (1.12, .284)],
      1.11, recess, .012)
for z in (-1.28, .73):
    for side in (-1, 1):
        cylinder("Clamp socket rim", (side * 1.07, .20, z), (side * 1.18, .20, z), .28, steel)
        cylinder("Clamp socket center", (side * 1.17, .20, z), (side * 1.19, .20, z), .16, recess)

cylinder("Windage turret shoulder", (-.86, CENTER, -.64), (-1.21, CENTER, -.64), .91, shell)
cylinder("Windage turret cap", (-1.17, CENTER, -.64), (-1.50, CENTER, -.64), .83, mount, knurled=True)
cylinder("Windage cap face", (-1.48, CENTER, -.64), (-1.52, CENTER, -.64), .69, shell)
slot = [(-.38, .135), (.35, -.205), (.39, -.14), (-.35, .20)]
loft("Windage slot detail", [[point(x, CENTER + y, -.64 + z) for z, y in slot]
                              for x in (-1.522, -1.528)], recess)
cylinder("Elevation turret base", (0, 3.41, -.64), (0, 3.78, -.64), .54, shell)
cylinder("Elevation turret cap", (0, 3.73, -.64), (0, 4.00, -.64), .55, mount, knurled=True)

export_housing(Path(__file__).with_name("scope_2x.glb"), "Scope tube")
