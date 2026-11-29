"""Create the Bag Job reflex model with Blender: blender -b -P build_reflex_sight.py."""

from math import cos, pi, sin, tau
from pathlib import Path

import bmesh
import bpy


bpy.ops.wm.read_factory_settings(use_empty=True)


def finish(name, color, metallic, roughness):
    material = bpy.data.materials.new(name)
    if not material.node_tree:
        material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    return material


anodized = finish("Matte graphite anodize", (.034, .039, .047), .67, .47)
mount = finish("Dark steel adapter", (.043, .048, .054), .78, .42)
steel = finish("Blackened screw heads", (.071, .079, .085), .79, .32)
seal = finish("Lens gasket", (.015, .018, .020), .05, .61)
key = finish("Textured rubber controls", (.024, .027, .030), .03, .64)
index = finish("Recessed control icons", (.39, .43, .44), .35, .52)


def mesh(name, rings, material=None, bevel=0.0, *, closed=False, cap_start=True, smooth=False):
    count = len(rings[0])
    vertices = [(x * .001, -z * .001, y * .001) for ring in rings for x, y, z in ring]
    faces = []
    for i in range(len(rings) if closed else len(rings) - 1):
        start = i * count
        end = (i + 1) % len(rings) * count
        for j in range(count):
            k = (j + 1) % count
            faces.append((start + j, start + k, end + k, end + j))
    if not closed:
        if cap_start:
            faces.append(tuple(reversed(range(count))))
        faces.append(tuple(range(len(vertices) - count, len(vertices))))
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    geometry = bmesh.new()
    geometry.from_mesh(data)
    bmesh.ops.recalc_face_normals(geometry, faces=list(geometry.faces))
    geometry.to_mesh(data)
    geometry.free()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    if material:
        data.materials.append(material)
    if smooth:
        for polygon in data.polygons:
            polygon.use_smooth = True
        data.set_sharp_from_angle(angle=.65)
    if bevel:
        edge = obj.modifiers.new("Machined edges", "BEVEL")
        edge.width = bevel * .001
        edge.segments = 3
        edge.harden_normals = True
        normals = obj.modifiers.new("Weighted face normals", "WEIGHTED_NORMAL")
        normals.keep_sharp = True
    return obj


def panel(name, profile, span, material, bevel):
    return mesh(name, [[(x, y, z) for z, y in profile] for x in span], material, bevel)


def assembly(name, parts):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        for modifier in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.ops.object.join()
    bpy.context.object.name = name


base = [panel("Raised bridge", [(-23, 5.2), (-21, 7.4), (23, 7.4), (25, 6.2),
                                (23.5, 5.2)], (-15.9, 15.9), mount, .55)]
for side in (-1, 1):
    base.append(panel("Side saddle", [(-14, 0), (20, 0), (23, 2.5), (23, 5.5),
                                     (-16, 5.5), (-16, 2)], (side * 11.1, side * 15.6), mount, .48))
assembly("MountingBase", base)

body = [panel("Tapered housing", [(-24, 7.4), (-24.5, 13.7), (-21, 16.7),
                                 (-14, 16.7), (-10, 13.3), (13, 13.3), (17, 16.2),
                                 (23, 16.2), (25, 13.8), (25, 9.2), (22, 7.4)],
              (-14.9, 14.9), anodized, .85)]
body.append(panel("Emitter shroud", [(4, 13.25), (11, 16.4), (16, 17.5), (21, 17),
                                    (23, 14.3), (20, 13.25)], (-7.6, 7.6), anodized, .6))
body.append(panel("Recessed emitter window", [(9.8, 15.9), (13.8, 16.95), (14.4, 16.5), (10, 15.65)],
                  (-2.5, 2.5), seal, .17))

# The crown is rounded across its full width. The frame is a closed mesh with
# a separate inner shoulder for the gasket and the bowed glass.
aperture_center = 26.5
shoulder = [(12.9, -10.6), (13.7, -9.4), (14.15, -6.3), (14.25, -2.3),
            (13.95, 1.8), (13.15, 5.1), (11.75, 7.7), (9.7, 9.7),
            (7.3, 11.1), (4.9, 11.95), (2.4, 12.45), (0, 12.65)]
contour = shoulder + [(-x, y) for x, y in reversed(shoulder[:-1])]


def window(scale_x, scale_y, depth):
    return [(x * scale_x, aperture_center + y * scale_y, depth - y * scale_y * .155)
            for x, y in contour]


body.append(mesh("Sculpted lens hood", [window(*section) for section in (
    (1.07, 1.13, -16.2), (1.11, 1.17, -16.8), (1.11, 1.17, -22.2),
    (1.075, 1.13, -23.4), (1.02, 1.04, -23.4), (1.00, 1.00, -22.8),
    (1.00, 1.00, -17.0), (1.025, 1.04, -16.2),
)], anodized, closed=True, smooth=True))
body.append(mesh("Sealing lip", [window(*section) for section in (
    (1.003, 1.003, -20.0), (1.003, 1.003, -21.3),
    (.971, .963, -21.4), (.971, .963, -20.1),
)], seal, closed=True))


def socket(side, y, z, radius, face_x=14.9):
    def ring(depth, scale, hexagon=False):
        points = []
        for i in range(36):
            angle = i * tau / 36
            r = radius * scale
            if hexagon:
                r *= cos(pi / 6) / cos((i % 6 - 3) * tau / 36)
            points.append((side * (face_x + depth), y + r * cos(angle), z + r * sin(angle)))
        return points

    return [
        mesh("Socket rim", [ring(*row) for row in ((-.2, 1.0), (.10, 1.0), (.48, .81),
                                                  (.48, .51, True), (.05, .51, True), (-.2, .65))],
             steel, closed=True),
        mesh("Socket recess", [ring(-.02, .54, True), ring(.066, .54, True)], seal),
    ]


for side in (-1, 1):
    for z in (-11.2, 10.8):
        body.extend(socket(side, 10.3, z, 1.45))
    body.extend(socket(side, 12.25, 20.3, 2.55))

for z in (-3.7, 3.7):
    rim = [(z - 3.2, 9.2), (z + 3.0, 9.2), (z + 3.3, 10.1), (z + 3.3, 11.85),
           (z + 2.5, 12.55), (z - 2.6, 12.55), (z - 3.2, 11.7)]
    body.append(panel("Control bezel", rim, (-15.2, -14.8), mount, .25))
    body.append(panel("Brightness button", [(z - 2.4, 9.6), (z + 2.4, 9.6), (z + 2.6, 11.35),
                                             (z + 1.9, 12.1), (z - 1.9, 12.1), (z - 2.6, 11.35)],
                      (-15.75, -15.15), key, .26))
    body.append(panel("Brightness bar", [(z - 1.05, 10.66), (z + 1.05, 10.66), (z + 1.05, 11.03),
                                         (z - 1.05, 11.03)], (-15.78, -15.74), index, .04))
    if z < 0.0:
        body.append(panel("Plus stroke", [(z - .18, 9.9), (z + .18, 9.9), (z + .18, 11.8),
                                          (z - .18, 11.8)], (-15.79, -15.75), index, .04))

assembly("Housing", body)


# The outer rim of the convex pane seats in the gasket and the innermost cap
# fills the center of the aperture.
mesh("Lens", [window(.979 * scale, .972 * scale, -20.75 - 1.35 * (1.0 - scale * scale))
              for scale in (1.0, .8, .6, .4, .2, .03)], cap_start=False, smooth=True)
bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name("reflex_sight.glb")),
                         export_format="GLB", export_animations=False)
