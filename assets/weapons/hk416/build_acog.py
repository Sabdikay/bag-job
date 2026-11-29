"""Export a compact ACOG-style optic for the Bag Job HK416 viewmodel."""

from math import cos, sin, tau
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from attachment_mesh import cylinder, export_housing, loft, material, panel, point


bpy.ops.wm.read_factory_settings(use_empty=True)
CENTER = 2.70


shell = material("Satin graphite housing", (.053, .058, .064), .61, .50)
clamp = material("Dark rail block", (.032, .037, .044), .66, .46)
rubber = material("Recessed lens surround", (.012, .016, .019), .18, .66)
steel = material("Machined edges", (.081, .088, .096), .74, .36)
fiber = material("Red light collector", (.63, .020, .012), .14, .35, .22)


def ellipse(z, width, height, brow=0):
    return [point(width * cos(a), CENTER + height * sin(a), z - brow * max(sin(a), 0))
            for a in (i * tau / 56 for i in range(56))]


loft("Main optic housing", [ellipse(*station) for station in (
    (3.52, .98, 1.00), (3.37, 1.12, 1.12), (2.99, 1.12, 1.12),
    (2.53, .95, .98), (2.19, 1.01, 1.08), (.75, 1.14, 1.23),
    (-.43, 1.20, 1.25), (-1.26, 1.36, 1.29), (-2.54, 1.43, 1.42, .14),
    (-3.08, 1.43, 1.38, .45), (-3.20, 1.36, 1.31, .48),
    (-3.20, 1.16, 1.13, .48), (-2.83, 1.13, 1.11, .30),
    (-1.97, 1.06, 1.02), (-.86, .94, .92), (.91, .84, .85),
    (2.33, .83, .83), (3.10, .82, .82), (3.52, .85, .86),
)], shell, loop=True, smooth=True)
loft("Objective bezel", [ellipse(z, width, height) for z, width, height in (
    (-2.69, 1.14, 1.10), (-2.75, 1.15, 1.11), (-2.80, 1.06, 1.02), (-2.65, 1.05, 1.01),
)], rubber, loop=True, smooth=True)
loft("Ocular rim", [ellipse(z, radius, radius) for z, radius in (
    (3.32, 1.08), (3.59, .99), (3.61, .82), (3.43, .81),
)], clamp, loop=True, smooth=True)

panel("Rail shoe", [(-3.58, .02), (-3.31, .46), (2.98, .46), (3.25, .30), (3.25, -.05), (-3.43, -.05)],
      1.08, clamp, .09)
panel("Saddle", [(-3.24, .45), (-2.54, .66), (-1.65, 1.44), (-.92, 1.77),
                  (2.27, 1.81), (2.50, .57), (2.32, .45)], .87, shell, .15)
for z in (-2.72, 2.43):
    cylinder("Mount fastener", (1.05, .23, z), (1.29, .23, z), .31, clamp, knurled=True)
    cylinder("Mount pin", (-1.06, .23, z), (-1.12, .23, z), .18, steel)

cylinder("Side turret seat", (-.91, 2.80, 1.10), (-1.16, 2.80, 1.10), .66, shell)
cylinder("Side turret cap", (-1.12, 2.80, 1.10), (-1.50, 2.80, 1.10), .60, clamp, knurled=True)
cylinder("Top turret seat", (0, 3.65, 1.38), (0, 4.16, 1.38), .58, shell)
cylinder("Top turret cap", (0, 4.10, 1.38), (0, 4.49, 1.38), .52, clamp, knurled=True)

collector = [(-.27, 3.96, .61), (-.31, 3.99, -.25), (-.37, 4.06, -1.35), (-.46, 4.10, -2.70)]
for start, end in zip(collector, collector[1:]):
    cylinder("Fiber optic strip", start, end, .071, fiber)
for x, y, z in (collector[0], collector[-1]):
    cylinder("Collector clip", (x, y - .11, z), (x, y + .08, z), .115, steel)

export_housing(Path(__file__).with_name("acog.glb"), "Main optic housing")
