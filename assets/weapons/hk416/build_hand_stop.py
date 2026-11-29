"""Export the low-profile hand stop for the Bag Job HK416."""

from math import cos, sin, tau
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from attachment_mesh import ART_SCALE, cylinder, export_housing, loft, material, panel, point


bpy.ops.wm.read_factory_settings(use_empty=True)
polymer = material("Molded graphite", (.038, .041, .046), .06, .73)
rail = material("Rail shoe", (.021, .024, .029), .33, .57)
insert = material("Recessed screw", (.062, .065, .072), .55, .46)
socket = material("Screw socket", (.012, .014, .017), .25, .71)

outline = [
    (-3.14, -.11), (3.17, -.11), (3.17, -.54), (3.07, -1.45),
    (2.97, -1.54), (2.85, -1.50), (2.81, -1.38), (2.79, -1.13),
    (2.67, -.94), (2.43, -.81), (2.14, -.74), (.31, -.65),
    (.18, -.80), (.04, -.81), (-.09, -.65), (-1.35, -.73),
    (-1.96, -.85), (-2.32, -.99), (-2.47, -1.17), (-2.48, -1.38),
    (-2.43, -1.57), (-2.49, -1.71), (-2.63, -1.75), (-2.75, -1.68),
    (-3.14, -1.09), (-3.25, -.84),
]
shell = loft("Hand stop", [[point(x, y, z) for z, y in outline] for x in (-.91, .91)], polymer)

opening = [
    (-2.85, -.36), (-2.75, -.30), (-1.90, -.31), (-.85, -.38),
    (-.71, -.43), (-.80, -.50), (-1.72, -.63), (-2.71, -.84),
    (-2.84, -.86), (-2.93, -.80),
]
cutter = loft("Cutout", [[point(x, y, z) for z, y in opening] for x in (-1.3, 1.3)], polymer)
bpy.context.view_layer.objects.active = shell
cutout = shell.modifiers.new("Triangular cutout", "BOOLEAN")
cutout.operation = "DIFFERENCE"
cutout.object = cutter
bpy.ops.object.modifier_apply(modifier=cutout.name)
bpy.data.objects.remove(cutter, do_unlink=True)

bevel = shell.modifiers.new("Soft molded edges", "BEVEL")
bevel.width = .085 * ART_SCALE
bevel.segments = 3
bevel.harden_normals = True
bpy.ops.object.modifier_apply(modifier=bevel.name)

panel("Rail shoe", [(-3.19, -.18), (-3.10, .105), (3.07, .105), (3.23, .02),
                    (3.13, -.18)], .94, rail, .045)
for tooth in range(16):
    z = -1.96 + tooth * .272
    if abs(z - .12) < .24:
        continue
    y = -.66 - abs(z) * .051
    panel("Molded tread", [(z - .056, y + .05), (z + .06, y + .05),
                           (z + .045, y - .095), (z - .04, y - .095)],
          .76, polymer, .018)

for side in (-1, 1):
    cylinder("Screw rim", (side * .88, -.39, .05), (side * .943, -.39, .05), .25, rail)
    cylinder("Screw head", (side * .92, -.39, .05), (side * .962, -.39, .05), .186, insert)
    hexagon = [(cos(i * tau / 6), sin(i * tau / 6)) for i in range(6)]
    loft("Hex socket", [[point(side * x, -.39 + dy * .091, .05 + dz * .091)
                          for dy, dz in hexagon] for x in (.958, .964)], socket)

export_housing(Path(__file__).with_name("hand_stop.glb"), "Hand stop")
