"""Build the modular display rack and its padded hook for Bag Job."""

from pathlib import Path
import sys

import bpy

OUT = Path(__file__).resolve().parent
sys.path.insert(0, str(OUT.parent / "hk416"))
from attachment_mesh import ART_SCALE, cylinder, material, panel, point


def box(name, at, size, finish, chamfer=0.0):
    x, y, z = at
    width, height, depth = size
    bpy.ops.mesh.primitive_cube_add(size=1, location=point(x/ART_SCALE, y/ART_SCALE, z/ART_SCALE))
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = (width, depth, height)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(finish)
    if chamfer:
        bevel = obj.modifiers.new("Softened edges", "BEVEL")
        bevel.width = chamfer
        bevel.segments = 3
        normals = obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
        normals.keep_sharp = True


def export(filename):
    bpy.ops.export_scene.gltf(filepath=str(OUT / filename), export_format="GLB",
                             export_animations=False, export_apply=True)


bpy.ops.wm.read_factory_settings(use_empty=True)
steel = material("Graphite powder coat", (.057,.067,.073), .43,.58)
inset = material("Recessed panel", (.035,.041,.047), .31,.67)
edge = material("Machined rails", (.082,.092,.098), .56,.47)
bronze = material("Warm rack stripe", (.57,.29,.097), .22,.59)
box("Wall plate", (0,0,0), (2.42,1.28,.058), steel, .025)
box("Inset backing", (0,-.055,.036), (2.31,1.09,.022), inset, .018)
for y in [-.49,-.335,-.18,-.025,.13,.285,.44]:
    box("Horizontal runner", (0,y,.059), (2.22,.021,.027), edge, .004)
box("Header stripe", (0,.465,.050), (2.23,.012,.012), bronze, .002)
for x in (-1.145,1.145):
    for y in (-.55,0,.55):
        cylinder("Recessed corner bolt", (x/ART_SCALE,y/ART_SCALE,.031/ART_SCALE),
                 (x/ART_SCALE,y/ART_SCALE,.046/ART_SCALE), .013/ART_SCALE, edge)
export("smg_rack_panel.glb")

bpy.ops.wm.read_factory_settings(use_empty=True)
steel = material("Hook steel", (.11,.123,.131), .62,.45)
pad = material("Grip pads", (.027,.031,.032), .03,.76)
box("Rail foot", (0,0,.010), (.054,.054,.029), steel, .005)
box("Support arm", (0,-.014,.064), (.038,.023,.123), steel, .004)
box("Upright lip", (0,.003,.122), (.038,.055,.023), steel, .004)
box("Rubber saddle", (0,-.001,.079), (.042,.008,.074), pad, .003)
box("Rubber lip", (0,.013,.108), (.043,.033,.008), pad, .002)
for x in (-.017,.017):
    cylinder("Hook screw", (x/ART_SCALE,.016/ART_SCALE,.025/ART_SCALE),
             (x/ART_SCALE,.016/ART_SCALE,.029/ART_SCALE), .006/ART_SCALE, steel)
export("smg_rack_hook.glb")
