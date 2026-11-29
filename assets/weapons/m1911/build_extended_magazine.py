"""Export the extended magazine exterior in the game's Colt magazine space."""

from pathlib import Path
import sys

import bpy

OUT = Path(__file__).resolve().parent
sys.path.insert(0, str(OUT.parent / "hk416"))
from attachment_mesh import ART_SCALE, cylinder, export_housing, material, panel


bpy.ops.wm.read_factory_settings(use_empty=True)
steel = material("Blued magazine steel", (.075, .082, .090), .72, .39)
rubber = material("Graphite floorplate", (.027, .030, .034), .14, .62)
dark = material("Witness recess", (.017, .020, .024), .36, .56)

# Map the prop artist's side-view outline about the authored magazine pivot.
unit = .00055 / ART_SCALE


def profile(points):
    return [((122 - station) * unit, (289 - height) * unit) for station, height in points]


panel("Magazine shell", profile([
    (94, 218), (160, 226), (173, 283), (168, 303), (151, 350),
    (143, 355), (66, 345), (63, 339), (72, 291),
]), 12 * unit, steel, 1.8 * unit, segments=3)
panel("Floorplate", profile([
    (62, 341), (151, 353), (155, 359), (151, 369), (66, 358), (61, 351),
]), 15.0 * unit, rubber, 1.9 * unit, segments=3)
for side in (-1, 1):
    for station, height in [(122, 313), (119, 326), (116, 339)]:
        z, y = profile([(station, height)])[0]
        cylinder("Witness recess", (side * 11.94 * unit, y, z),
                 (side * 12.12 * unit, y, z), 2.2 * unit, dark)

export_housing(OUT / "extended_magazine.glb", "Magazine shell")
