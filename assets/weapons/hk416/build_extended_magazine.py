"""Export the alternate HK416 magazine prop at the stock model's pivot."""

from math import pi
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from attachment_mesh import ART_SCALE, export_housing, loft, material, panel, point


bpy.ops.wm.read_factory_settings(use_empty=True)
polymer = material("Graphite polymer", (.043, .049, .051), .08, .62)
inset = material("Recessed side panel", (.026, .030, .033), .10, .75)
rib = material("Raised ribs", (.056, .062, .065), .22, .55)
rubber = material("Molded baseplate", (.019, .021, .024), .04, .78)
amber = material("Amber index marks", (.53, .24, .068), .09, .55)
ink = material("Ivory capacity stamp", (.61, .60, .54), .02, .64)


outline = [
    (-2.24, 1.44), (2.61, .80), (2.12, -1.12), (1.69, -3.14),
    (1.04, -6.13), (.26, -9.24), (-.63, -12.48), (-1.02, -12.85),
    (-4.78, -12.04), (-5.06, -11.65), (-4.31, -8.92), (-3.66, -6.24),
    (-3.09, -3.61), (-2.66, -1.52), (-2.49, -.54),
]
panel("Magazine shell", outline, .91, polymer, .24, segments=4)
shell = bpy.data.objects["Magazine shell"]
recess = [(-1.78, .115), (1.82, .115), (1.82, 1.77), (-1.78, 1.77)]
cutter = loft("Feed-end opening",
              [[point(x, y, z) for z, y in recess] for x in (-.64, .64)], inset)
bpy.context.view_layer.objects.active = shell
cut = shell.modifiers.new("Follower recess", "BOOLEAN")
cut.operation = "DIFFERENCE"
cut.object = cutter
bpy.ops.object.modifier_apply(modifier=cut.name)
bpy.data.objects.remove(cutter, do_unlink=True)

panel("Panel", [(-2.61, -2.54), (1.68, -3.18), (.97, -6.23), (-.15, -10.66),
                (-.81, -11.74), (-4.24, -11.08), (-4.25, -10.3), (-3.51, -7.48)],
      .965, inset, .13, segments=4)
for index in range(5):
    y = -4.67 - index * 1.06
    z = -3.13 - index * .258
    rib_outline = [(z, y - .53), (z + 3.79, y + .27), (z + 3.74, y + .49),
                   (z + .06, y - .27)]
    panel("Diagonal rib", rib_outline, .997, rib, .055, segments=3)

panel("Angled baseplate", [(-5.06, -11.43), (-.55, -12.39), (-.44, -12.94),
                           (-.81, -13.37), (-4.98, -12.50), (-5.29, -12.15)],
      1.06, rubber, .21, segments=4)
panel("Baseplate index", [(-4.77, -11.86), (-3.73, -12.08), (-3.86, -12.27), (-4.86, -12.05)],
      1.064, amber, .028)

for side in (-1, 1):
    stamp = bpy.data.curves.new("40", "FONT")
    stamp.body = "40"
    stamp.align_x = "CENTER"
    stamp.size = .78 * ART_SCALE
    stamp.resolution_u = 3
    lettering = bpy.data.objects.new("Capacity stamp", stamp)
    bpy.context.collection.objects.link(lettering)
    lettering.location = point(side * .972, -11.32, -2.57)
    lettering.rotation_euler = (pi / 2, 0, side * pi / 2)
    lettering.data.materials.append(ink)
    bpy.ops.object.select_all(action="DESELECT")
    lettering.select_set(True)
    bpy.context.view_layer.objects.active = lettering
    bpy.ops.object.convert(target="MESH")

export_housing(Path(__file__).with_name("extended_magazine.glb"), shell.name)
