"""Export the open reflex sight used by the Bag Job HK416 model."""

from math import cos, sin, tau
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector


bpy.ops.wm.read_factory_settings(use_empty=True)
housing_parts = []


def material(name, color, metallic, roughness):
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None:
        mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    return mat


anodized = material("Reflex anodized graphite", (.057, .064, .071), .72, .39)
emitter = material("Reflex emitter cover", (.045, .050, .056), .35, .49)
clamp = material("Reflex phosphate clamp", (.037, .042, .046), .70, .43)
steel = material("Reflex fastener steel", (.087, .094, .102), .78, .30)
recess = material("Reflex recesses", (.013, .016, .018), .19, .59)
marking = material("Reflex index marks", (.54, .57, .55), .1, .62)


def point(x, y, z):
    return Vector((x, -z, y))


def mesh(name, vertices, faces, finish, bevel=0):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    if finish is None:
        return obj
    obj.data.materials.append(finish)
    housing_parts.append(obj)
    geometry = bmesh.new()
    geometry.from_mesh(data)
    bmesh.ops.recalc_face_normals(geometry, faces=geometry.faces)
    geometry.to_mesh(data)
    geometry.free()
    if bevel:
        edge = obj.modifiers.new("Edge highlights", "BEVEL")
        edge.width = bevel
        edge.segments = 2
        edge.harden_normals = True
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=edge.name)
    return obj


def section_mesh(name, sections, finish, bevel=0, closed=False):
    sides = len(sections[0])
    faces = []
    for index in range(len(sections) if closed else len(sections) - 1):
        start = index * sides
        end = (index + 1) % len(sections) * sides
        for side in range(sides):
            following = (side + 1) % sides
            faces.append((start + side, start + following, end + following, end + side))
    if not closed:
        last = (len(sections) - 1) * sides
        faces.extend((tuple(reversed(range(sides))), tuple(range(last, last + sides))))
    return mesh(name, sum(sections, []), faces, finish, bevel)


def side_panel(name, profile, left, right, finish, bevel=0):
    sections = [[point(x, y, z) for z, y in profile] for x in (left, right)]
    return section_mesh(name, sections, finish, bevel)


def emitter_section(z, width, top, bottom):
    return [point(x, y, z) for x, y in (
        (-width + 2, bottom), (width - 2, bottom), (width, bottom + 2),
        (width, top - 5), (width - 5, top), (-width + 5, top),
        (-width, top - 5), (-width, bottom + 2),
    )]


def window(z, width, height):
    # A flat crown and bowed sides give the frame its open, rounded silhouette.
    shoulder = [(.62, 1), (.76, .96), (.91, .76), (.98, .42), (1, .06),
                (.98, -.33), (.90, -.70), (.80, -.87), (.64, -.94)]
    contour = shoulder + [(-x, y) for x, y in reversed(shoulder)]
    return [point(x * width, y * height, z) for x, y in contour]


def dial_section(y, radius, teeth=False):
    section = []
    for i in range(96):
        angle = i * tau / 96
        r = radius - .55 if teeth and i % 4 in (0, 3) else radius
        section.append(point(r * cos(angle), y, -8 + r * sin(angle)))
    return section


def socket_bolt(side, x, y, z, radius):
    def ring(depth, scale, hexagon=False):
        section = []
        for i in range(24):
            angle = i * tau / 24
            size = radius * scale
            if hexagon:
                size /= cos((i % 4 - 2) * tau / 24)
            section.append(point(side * (x + depth), y + size * cos(angle), z + size * sin(angle)))
        return section

    section_mesh("Socket head", [ring(0, 1), ring(.7, .99), ring(1.2, .83),
                                ring(1.2, .48, True), ring(.35, .48, True), ring(0, .70)],
                 steel, closed=True)
    section_mesh("Socket floor", [ring(.15, .54, True), ring(.38, .54, True)], recess)


side_panel("Rail shoe", [(-43, 0), (-41, 8), (41, 8), (44, 4), (44, 0)], -20, 20, clamp, .85)
for side in (-1, 1):
    side_panel("Clamp jaw", [(-43, 7), (-39, 9), (41, 9), (43, 6), (42, -4),
                            (34, -4), (30, -1), (-30, -1), (-34, -4), (-42, -4)],
               side * 13, side * 20.5, clamp, .8)
    for z in (-33, 33):
        socket_bolt(side, 20.45, 3, z, 3.7)

side_panel("Main body", [(-44, 8), (-44, 17), (-38, 24), (-21, 24),
                        (-17, 19), (27, 19), (44, 16), (44, 11), (41, 8)],
           -19, 19, anodized, 1.2)
section_mesh("Emitter cover", [emitter_section(*profile) for profile in (
    (-4, 10.5, 18.5, 11), (5, 16.8, 23, 11), (18, 19.2, 32, 11),
    (34, 17, 32, 11), (43, 14, 23, 11),
)], emitter, .8)
for x in (-8, -4, 0, 4, 8):
    side_panel("Emitter rib", [(14, 28.8), (18, 32), (33, 32), (40, 25.8),
                              (39.6, 27), (33, 33.1), (18, 33.1)],
               x - 1.05, x + 1.05, emitter, .29)
for side in (-1, 1):
    socket_bolt(side, 18.95, 14, 22, 3.1)

section_mesh("Brightness dial", [dial_section(y, r, teeth) for y, r, teeth in (
    (17.5, 10.6, False), (20, 11.5, False), (20.5, 11.8, True),
    (23.8, 11.8, True), (24.6, 11, False), (25.3, 9.8, False),
)], anodized)
for x in (-3, 0, 3):
    side_panel("Dial index", [(-8, 25.28), (-8, 25.42), (-5, 25.42), (-5, 25.28)],
               x - .3, x + .3, marking)

glass_height = 42
window_sections = [window(z, width, height) for z, width, height in (
    (-39, 20.3, 20.6), (-37.7, 22, 22), (-26, 21.3, 21.5), (-24.8, 20, 20.1),
    (-24.8, 17, 16.9), (-27, 17.1, 17), (-37.5, 17.8, 17.9), (-39, 18.4, 18.6),
)]
for section in window_sections:
    for vertex in section:
        vertex.z += glass_height
frame = section_mesh("Lens frame", window_sections, anodized, closed=True)
for face in frame.data.polygons:
    face.use_smooth = True
frame.data.set_sharp_from_angle(angle=.64)

glass_vertices = window(0, 17.7, 17.8)
lens = mesh("Lens", glass_vertices, [tuple(reversed(range(len(glass_vertices))))], None)
lens.location = point(0, glass_height, -34) * .001

bpy.ops.object.select_all(action="DESELECT")
for part in housing_parts:
    part.select_set(True)
housing = housing_parts[0]
bpy.context.view_layer.objects.active = housing
bpy.ops.object.join()
housing.name = "Housing"
for obj in (housing, lens):
    obj.data.name = obj.name
    for vertex in obj.data.vertices:
        vertex.co *= .001

bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name("reflex_sight.glb")),
                          export_format="GLB", export_animations=False)
