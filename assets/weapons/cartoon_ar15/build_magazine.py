"""Export the stock magazine for the cartoon AR-15 viewmodel."""

from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "hk416"))
from attachment_mesh import export_housing, loft, material, panel, point


bpy.ops.wm.read_factory_settings(use_empty=True)
shell_finish = material("Satin charcoal", (.058, .066, .071), .29, .54)
rib_finish = material("Pressed ribs", (.064, .073, .078), .25, .52)
pad_finish = material("Dark baseplate", (.025, .031, .035), .07, .74)

profile = [
    (-2.76, 1.18), (2.11, 1.18), (2.09, -.66), (1.98, -2.48),
    (1.72, -4.14), (1.30, -5.76), (.98, -6.51), (.69, -6.69),
    (-3.37, -5.94), (-3.60, -5.62), (-3.22, -4.07), (-2.94, -2.43),
    (-2.78, -.72),
]
panel("Magazine body", profile, 1.52, shell_finish, .24, segments=4)
shell = bpy.data.objects["Magazine body"]
recess = [(-2.64, .13), (1.83, .13), (1.83, 1.4), (-2.64, 1.4)]
cutter = loft("Open top",
              [[point(x, y, z) for z, y in recess] for x in (-1.08, 1.08)], shell_finish)
bpy.context.view_layer.objects.active = shell
cut = shell.modifiers.new("Cartridge recess", "BOOLEAN")
cut.operation = "DIFFERENCE"
cut.object = cutter
bpy.ops.object.modifier_apply(modifier=cut.name)
bpy.data.objects.remove(cutter, do_unlink=True)

for index in range(3):
    z = -2.29 + index * 1.25
    rib_profile = [
        (z, -.98), (z + .22, -.98), (z + .25, -2.28),
        (z + .08, -3.84), (z - .16, -4.90), (z - .37, -4.88),
        (z - .15, -3.82), (z, -2.28),
    ]
    panel("Rounded stamped rib", rib_profile, 1.56, rib_finish, .058, segments=3)

panel("Low rounded baseplate", [
    (-3.61, -5.55), (1.04, -6.37), (1.14, -6.56), (.99, -6.90),
    (.69, -7.03), (-3.67, -6.25), (-3.86, -5.99),
], 1.62, pad_finish, .20, segments=4)

export_housing(Path(__file__).with_name("stock_magazine.glb"), shell.name)
