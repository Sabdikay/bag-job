"""Export the side flashlight prop for the Bag Job HK416."""

from math import cos, sin, tau
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from attachment_mesh import cylinder, export_housing, loft, material, panel, point


bpy.ops.wm.read_factory_settings(use_empty=True)
body = material("Charcoal anodized housing", (.042, .049, .056), .60, .49)
edge = material("Machined gunmetal", (.075, .082, .092), .68, .40)
metal = material("Blackened mount", (.026, .031, .037), .52, .56)
rubber = material("Rubber switch and seams", (.013, .017, .021), .08, .81)
reflector = material("Satin reflector", (.42, .49, .53), .80, .26)
lens = material("Pale lens", (.62, .76, .82), .18, .22, glow=.48)
accent = material("Switch indicator", (.33, .42, .46), .28, .49)

center = -1.15


def tube(name, start, end, radius, finish, *, knurled=False):
    cylinder(name, (0, center, start), (0, center, end), radius, finish, knurled)


def ring(name, profile, finish):
    sections = [
        [point(radius * cos(i * tau / 32), center + radius * sin(i * tau / 32), z) for i in range(32)]
        for radius, z in profile
    ]
    loft(name, sections, finish, loop=True, smooth=True)


tube("Main housing", -2.02, 2.12, .64, body)
tube("Front collar", -2.55, -1.65, .70, edge)
tube("Gasket", -2.20, -2.07, .708, rubber)
tube("Gripped tail cap", 1.95, 3.03, .648, metal, knurled=True)
tube("Tail seam", 2.08, 2.22, .65, rubber)
tube("Rear switch", 2.91, 3.17, .46, rubber)

ring("Open flared head", [
    (.66, -2.36), (.82, -2.67), (.84, -3.43), (.77, -3.65),
    (.61, -3.65), (.62, -3.48), (.59, -2.80), (.57, -2.44),
], body)
ring("Stepped bezel", [
    (.82, -3.36), (.87, -3.49), (.82, -3.69), (.65, -3.69),
    (.62, -3.56), (.69, -3.41),
], edge)
for index in range(4):
    angle = index * tau / 4 + tau / 8
    angles = [angle + offset for offset in (-.14, .14)]
    sections = [
        [point(radius * cos(a), center + radius * sin(a), z)
         for radius, a in ((.68, angles[0]), (.85, angles[0]), (.85, angles[1]), (.68, angles[1]))]
        for z in (-3.63, -3.77)
    ]
    loft("Raised bezel tooth", sections, edge)

ring("Reflector bowl", [
    (.65, -3.65), (.62, -3.63), (.40, -3.20), (.15, -3.02),
    (.15, -2.96), (.53, -3.18),
], reflector)
tube("Light aperture", -3.21, -3.04, .23, lens)

panel("Rail saddle", [
    (-1.68, -.81), (-1.57, -.20), (-1.41, -.015), (1.32, -.015),
    (1.62, -.20), (1.72, -.71), (1.34, -.84),
], .55, metal, .062, segments=3)
for index in range(6):
    z = -1.29 + index * .50
    panel("Mount tooth", [(z - .17, -.14), (z - .115, .10), (z + .115, .10),
                         (z + .17, -.14)], .63, edge, .035)
for z in (-.99, .87):
    cylinder("Cross screw", (-.58, -.35, z), (.58, -.35, z), .12, metal)
    cylinder("Screw head", (.55, -.35, z), (.665, -.35, z), .16, edge)

cylinder("Raised switch seat", (0, -1.62, .46), (0, -1.81, .46), .27, edge)
cylinder("Rubber switch", (0, -1.77, .46), (0, -1.875, .46), .22, rubber, knurled=True)
cylinder("Switch indicator", (-.25, -1.72, -.42), (-.25, -1.76, -.42), .073, accent)

export_housing(Path(__file__).with_name("side_flashlight.glb"), "Main housing")
