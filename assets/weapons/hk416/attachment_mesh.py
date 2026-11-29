"""Mesh primitives for the Blender attachment exporters."""

from math import cos, sin, tau

import bmesh
import bpy
from mathutils import Vector


ART_SCALE = .017


def material(name, color, metallic, roughness, glow=0):
    finish = bpy.data.materials.new(name)
    if finish.node_tree is None:
        finish.use_nodes = True
    shader = finish.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Emission Color"].default_value = (*color, 1)
    shader.inputs["Emission Strength"].default_value = glow
    return finish


def point(x, y, z):
    return Vector((x, -z, y)) * ART_SCALE


def loft(name, rings, finish, loop=False, smooth=False):
    sides = len(rings[0])
    faces = []
    for row in range(len(rings) if loop else len(rings) - 1):
        a = row * sides
        b = (row + 1) % len(rings) * sides
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((a + i, a + j, b + j, b + i))
    if not loop:
        last = (len(rings) - 1) * sides
        faces.extend((tuple(reversed(range(sides))), tuple(range(last, last + sides))))
    data = bpy.data.meshes.new(name)
    data.from_pydata(sum(rings, []), [], faces)
    geometry = bmesh.new()
    geometry.from_mesh(data)
    bmesh.ops.recalc_face_normals(geometry, faces=geometry.faces)
    geometry.to_mesh(data)
    geometry.free()
    if smooth:
        for face in data.polygons:
            face.use_smooth = True
        data.set_sharp_from_angle(angle=.53)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(finish)
    return obj


def panel(name, profile, width, finish, bevel, *, segments=2):
    obj = loft(name, [[point(x, y, z) for z, y in profile] for x in (-width, width)], finish)
    modifier = obj.modifiers.new("Beveled silhouette", "BEVEL")
    modifier.width = bevel * ART_SCALE
    modifier.segments = segments
    modifier.harden_normals = True
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def cylinder(name, start, end, radius, finish, knurled=False):
    start, end = point(*start), point(*end)
    axis = end - start
    basis = axis.normalized().to_track_quat('Z', 'Y')
    rings = []
    for depth, rim in ((0, .9), (.12, 1), (.88, 1), (1, .9)):
        ring = []
        for i in range(64):
            angle = i * tau / 64
            tooth = .94 if knurled and i % 4 in (0, 3) else 1
            size = ART_SCALE * radius * rim * tooth
            ring.append(start + axis * depth + basis @ Vector((size * cos(angle), size * sin(angle), 0)))
        rings.append(ring)
    loft(name, rings, finish, smooth=not knurled)


def export_housing(path, root):
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = bpy.data.objects[root]
    bpy.ops.object.join()
    bpy.context.object.name = "Housing"
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_animations=False)
