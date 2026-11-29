"""Export the stylized muzzle brake exterior for the Bag Job viewmodel."""

from math import cos, sin, tau
from pathlib import Path

import bmesh
import bpy


bpy.ops.wm.read_factory_settings(use_empty=True)
ART_SCALE = .018
SIDES = 40


def finish(name, color, metallic, roughness):
    material = bpy.data.materials.new(name)
    if material.node_tree is None:
        material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    return material


blackened = finish("Blackened steel", (.038, .043, .049), .61, .48)
edges = finish("Burnished rim", (.063, .068, .075), .74, .36)
shadow = finish("Port shadow", (.011, .013, .016), .22, .68)


def surface(name, profile, material, start=0, sides=SIDES, loop_profile=False):
    # Profile stations are visual proportions along the in-game Z axis.
    closed_circle = sides == SIDES
    count = sides if closed_circle else sides + 1
    vertices = []
    for depth, radius, sweep in profile:
        for i in range(count):
            angle = (start + i) * tau / SIDES
            y = sin(angle)
            vertices.append((cos(angle) * radius * ART_SCALE,
                             -(depth + sweep * y) * ART_SCALE, y * radius * ART_SCALE))
    faces = []
    for station in range(len(profile) if loop_profile else len(profile) - 1):
        first = station * count
        next_station = (station + 1) % len(profile) * count
        for i in range(sides):
            j = (i + 1) % count
            faces.append((first + i, first + j, next_station + j, next_station + i))
    if not closed_circle:
        faces.extend(tuple(station * count + i for station in range(len(profile))) for i in (0, count - 1))
    elif not loop_profile:
        faces.append(tuple(reversed(range(count))))
        faces.append(tuple(range(len(vertices) - count, len(vertices))))

    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    geometry = bmesh.new()
    geometry.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(geometry, faces=geometry.faces)
    geometry.to_mesh(mesh)
    geometry.free()
    for face in mesh.polygons:
        face.use_smooth = True
    mesh.set_sharp_from_angle(angle=.6)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(material)


surface("Mount collar", [(2.04, .65, 0), (1.91, .77, 0), (1.55, .94, 0),
                         (1.16, .96, 0), (.99, .90, 0), (.74, .99, 0)], blackened)
surface("Collar accent", [(1.51, .94, 0), (1.47, .985, 0), (1.34, .985, 0),
                          (1.30, .955, 0)], edges)

# Two exterior rails and swept bands form the silhouette of the side windows.
for start in (5, 25):
    surface("Outer rail", [(.95, 1.0, 0), (-3.30, 1.0, 0),
                           (-3.30, .81, 0), (.95, .81, 0)], blackened, start, 10, True)
for depth in (.54, -.75, -2.06):
    for start in (-6, 14):
        surface("Swept band", [(depth + .15, .985, .49), (depth + .09, 1.02, .49),
                               (depth - .09, 1.02, .49), (depth - .16, .965, .49),
                               (depth - .15, .78, .49), (depth + .14, .78, .49)], blackened,
                start, 12, True)

# Opaque dark shapes give the windows and the end face depth in the viewmodel.
surface("Window backing", [(.83, .31, 0), (-3.05, .31, 0)], shadow)
surface("End crown", [(-3.0, .98, 0), (-3.10, 1.02, 0), (-3.34, .99, 0),
                      (-3.47, .89, 0)], blackened)
surface("End face inset", [(-3.46, .46, 0), (-3.48, .39, 0)], shadow)

bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name("muzzle_brake.glb")),
                          export_format="GLB", export_animations=False)
