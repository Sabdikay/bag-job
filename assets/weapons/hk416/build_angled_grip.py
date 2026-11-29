"""Export the molded angled foregrip for the Bag Job HK416 viewmodel."""

from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from attachment_mesh import cylinder, export_housing, material, panel


bpy.ops.wm.read_factory_settings(use_empty=True)
shell = material("Graphite polymer", (.045, .048, .052), .08, .76)
shoe = material("Dark rail insert", (.029, .033, .038), .47, .55)
tread = material("Grip panel", (.023, .027, .030), .06, .81)
steel = material("Recessed hardware", (.067, .072, .077), .51, .49)


panel("Rail shoe", [(-3.13, .10), (-3.02, .18), (3.13, .18), (3.29, .02),
                    (3.12, -.31), (-3.21, -.31)], .94, shoe, .055)
panel("Molded frame", [(-3.19, -.20), (-2.99, -.13), (-.39, -.16), (-.18, -.007),
                       (1.07, .045), (2.79, -.13), (3.20, -.26), (3.27, -.49),
                       (2.89, -.67), (.38, -.59), (.05, -.74), (-.26, -.54),
                       (-2.98, -.49), (-3.24, -.43)], 1.01, shell, .085)

# The front spine and angled palm surface leave an open triangular profile.
panel("Forward brace", [(-3.17, -.41), (-2.81, -.43), (-1.54, -1.88),
                         (-1.64, -2.21), (-1.88, -2.18), (-2.97, -.91)], .88, shell, .065)
panel("Palm ramp", [(-1.96, -1.95), (-.40, -.75), (.09, -.47), (.45, -.61),
                    (.38, -.99), (-1.17, -2.14), (-1.61, -2.40), (-1.88, -2.33)],
      .99, shell, .11)
panel("Back stop", [(2.44, -.53), (2.83, -.44), (3.14, -.49), (3.06, -.92),
                    (2.83, -1.55), (2.60, -1.61), (2.42, -1.38), (2.55, -.83)],
      .86, shell, .09)

for i in range(8):
    z = -1.52 + i * .21
    y = -2.42 + (z + 1.61) * .71
    panel("Palm tread", [(z - .04, y - .03), (z + .046, y + .025),
                         (z + .078, y + .094), (z - .012, y + .078)],
          .91, tread, .018)

for side in (-1, 1):
    for z, y, width in ((-1.63, -2.05, .99), (2.68, -1.17, .86)):
        cylinder("Fastener rim", (side * (width - .03), y, z), (side * (width + .045), y, z), .16, steel)
        cylinder("Fastener inset", (side * (width + .035), y, z), (side * (width + .053), y, z), .099, tread)

export_housing(Path(__file__).with_name("angled_grip.glb"), "Molded frame")
