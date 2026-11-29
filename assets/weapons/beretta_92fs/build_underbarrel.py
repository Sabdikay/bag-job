"""Export the two Bag Job Beretta underbarrel props with Blender."""

from math import cos, sin, tau
from pathlib import Path
import sys

import bpy

OUT = Path(__file__).resolve().parent
sys.path.insert(0, str(OUT.parent / "hk416"))
from attachment_mesh import cylinder, export_housing, loft, material, panel, point


def finishes():
    return (
        material("Matte graphite anodize", (.037, .043, .052), .62, .47),
        material("Blackened gunmetal", (.062, .071, .079), .76, .36),
        material("Rubber seals and controls", (.013, .017, .021), .06, .72),
    )


def collar(name, y, profile, finish):
    rings = [[point(radius * cos(angle), y + radius * sin(angle), depth)
              for angle in (i * tau / 48 for i in range(48))]
             for radius, depth in profile]
    loft(name, rings, finish, loop=True, smooth=True)


def saddle(metal, rubber):
    panel("Saddle bridge", [(-.99, -.04), (.91, -.04), (1.02, -.17),
                           (.94, -.33), (-1.01, -.33), (-1.09, -.18)],
          .92, metal, .045, segments=3)
    for side in (-1, 1):
        sections = [[point(side * x, y, z) for x, y in (
            (.85, -.21), (1.05, -.16), (1.08, .22), (.98, .30),
            (.893, .235), (.885, -.04),
        )] for z in (-.85, .77)]
        loft("Frame saddle side", sections, metal)
        for z in (-.52, .55):
            cylinder("Low profile fastener", (side * 1.035, .025, z),
                     (side * 1.103, .025, z), .103, metal)
            cylinder("Dark socket", (side * 1.097, .025, z), (side * 1.11, .025, z), .044, rubber)


def switches(z, y, metal, rubber):
    for side in (-1, 1):
        cylinder("Switch seat", (side * .63, y, z), (side * .91, y, z), .22, metal)
        cylinder("Rubber switch", (side * .89, y, z), (side * .97, y, z), .158, rubber, knurled=True)


def flashlight():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    body, steel, rubber = finishes()
    reflector = material("Satin reflector", (.47, .52, .59), .75, .28)
    glass = material("Pale emitter", (.67, .80, .92), .14, .26, glow=.42)
    saddle(steel, rubber)
    y = -.89
    panel("Light chassis", [(-1.58, -.67), (-1.21, -.26), (1.08, -.26), (1.47, -.53),
                           (1.47, -1.07), (1.16, -1.39), (-1.27, -1.43), (-1.58, -1.22)],
          .645, body, .107, segments=3)
    cylinder("Tail cap", (0, y, 1.18), (0, y, 1.55), .55, steel, knurled=True)
    collar("Beveled flashlight bezel", y, [
        (.58, -1.23), (.72, -1.40), (.745, -1.89), (.694, -2.02),
        (.564, -2.02), (.55, -1.94), (.58, -1.45),
    ], body)
    collar("Bezel trim", y, [
        (.723, -1.81), (.764, -1.86), (.742, -1.966), (.61, -2.005),
        (.572, -1.981), (.611, -1.89),
    ], steel)
    collar("Reflector bowl", y, [(.575, -1.979), (.54, -1.925), (.23, -1.54),
                                (.15, -1.49), (.15, -1.44), (.55, -1.89)], reflector)
    cylinder("Emitter lens", (0, y, -1.557), (0, y, -1.51), .208, glass)
    switches(.93, -.754, steel, rubber)
    export_housing(OUT / "underbarrel_flashlight.glb", "Light chassis")


def laser():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    body, steel, rubber = finishes()
    green = material("Green optical window", (.017, .51, .095), .21, .31, glow=1.2)
    saddle(steel, rubber)
    panel("Laser chassis", [(-1.24, -.68), (-1.04, -.37), (.88, -.28), (1.39, -.57),
                            (1.45, -.96), (1.16, -1.22), (-.97, -1.22), (-1.28, -1.05)],
          .69, body, .09, segments=3)
    panel("Laser faceplate", [(-1.50, -.69), (-1.40, -.51), (-1.09, -.45), (-1.01, -1.10),
                             (-1.25, -1.15), (-1.49, -1.00)],
          .58, steel, .07, segments=3)
    collar("Recessed aperture", -.84, [(.30, -1.37), (.28, -1.47), (.25, -1.59),
                                      (.165, -1.59), (.125, -1.51), (.13, -1.38)], rubber)
    cylinder("Green lens", (0, -.84, -1.531), (0, -.84, -1.482), .136, green)
    switches(.93, -.786, steel, rubber)
    export_housing(OUT / "underbarrel_laser.glb", "Laser chassis")


flashlight()
laser()
