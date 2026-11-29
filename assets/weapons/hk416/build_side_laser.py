"""Export the side-mounted laser prop for the Bag Job HK416."""

from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from attachment_mesh import cylinder, export_housing, loft, material, panel, point


bpy.ops.wm.read_factory_settings(use_empty=True)
shell = material("Graphite housing", (.055, .062, .067), .56, .51)
shoulder = material("Machined edges", (.085, .094, .101), .58, .43)
dark = material("Blackened hardware", (.024, .029, .033), .48, .58)
seal = material("Rubber rings", (.014, .018, .021), .08, .76)
glass = material("Dark aperture", (.012, .035, .031), .18, .29)
emitter = material("Green emitter", (.017, .86, .14), .14, .26, glow=1.8)

panel("Housing shell", [
    (-2.26, -.96), (-2.10, -.54), (-1.63, -.44), (1.73, -.44),
    (2.12, -.62), (2.16, -1.17), (1.96, -1.40), (-1.85, -1.45),
    (-2.19, -1.23),
], 1.30, shell, .13, segments=3)
panel("Front shoulder", [(-2.39, -1.26), (-2.36, -.75), (-2.14, -.51),
                         (-1.98, -.58), (-1.98, -1.36), (-2.20, -1.39)],
      1.20, shoulder, .084, segments=3)
panel("Rear seam", [(1.85, -.48), (2.10, -.64), (2.14, -1.16),
                    (1.98, -1.39), (1.78, -1.41), (1.90, -1.14)], 1.24, seal, .054)

# The rail shoe faces inward when the assembled prop is rotated in Godot.
panel("Rail shoe", [(-1.72, -.56), (-1.62, -.10), (-1.44, .080), (1.51, .080),
                    (1.70, -.11), (1.84, -.49)], .58, dark, .063)
for index in range(5):
    z = -1.22 + index * .61
    panel("Mount tooth", [(z - .19, -.11), (z - .14, .115), (z + .12, .115),
                         (z + .19, -.11)], .64, shoulder, .032)
for z in (-1.17, .88):
    cylinder("Clamp stud", (-.68, -.25, z), (-.54, -.25, z), .15, dark)
    cylinder("Clamp stud", (.54, -.25, z), (.68, -.25, z), .15, dark)

for x, finish in ((-.68, emitter), (.68, glass)):
    y = -.97
    cylinder("Front collar", (x, y, -2.05), (x, y, -2.69), .54, dark, knurled=True)
    cylinder("Aperture rim", (x, y, -2.56), (x, y, -2.77), .425, shoulder)
    cylinder("Gasket", (x, y, -2.70), (x, y, -2.791), .288, seal)
    cylinder("Recessed window", (x, y, -2.735), (x, y, -2.795), .20, finish)
    cylinder("Adjustment knob", (x, -1.39, -.96), (x, -1.73, -.96), .29, dark, knurled=True)
    loft("Knob slot", [
        [point(x + dx, depth, -.96 + dz) for dx, dz in ((-.17, -.037), (.17, -.037), (.17, .037), (-.17, .037))]
        for depth in (-1.716, -1.743)
    ], seal)

panel("Raised switch ledge", [(-.25, -1.33), (1.51, -1.33), (1.35, -1.51), (-.07, -1.53)],
      .91, shoulder, .066)
cylinder("Mode dial", (.56, -1.47, .64), (.56, -1.83, .64), .38, dark, knurled=True)
cylinder("Dial inset", (.56, -1.78, .64), (.56, -1.844, .64), .29, seal)
cylinder("Indicator", (-.42, -1.51, .74), (-.42, -1.544, .74), .13, glass)

export_housing(Path(__file__).with_name("side_laser.glb"), "Housing shell")
