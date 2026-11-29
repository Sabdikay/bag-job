"""Export the stylized compensator exterior for the Bag Job viewmodel."""

from math import cos, pi, sin, tau
from pathlib import Path

import bmesh
import bpy


bpy.ops.wm.read_factory_settings(use_empty=True)
ART_SCALE = .017


def finish(name, color, metallic, roughness):
    material = bpy.data.materials.new(name)
    if material.node_tree is None:
        material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    return material


steel = finish("Satin charcoal", (.037, .041, .045), .59, .50)
trim = finish("Edge polish", (.066, .071, .077), .69, .40)
shadow = finish("Recess shadow", (.010, .013, .016), .14, .72)


def point(angle, radius, depth):
    return (cos(angle) * radius * ART_SCALE, -depth * ART_SCALE, sin(angle) * radius * ART_SCALE)


def section(depth, radius, faceted=False):
    contour = []
    for i in range(48):
        angle = tau * i / 48
        facet = cos(pi / 6) / cos((angle + pi / 6) % (pi / 3) - pi / 6) if faceted else 1
        contour.append(point(angle, radius * facet, depth))
    return contour


def loft(name, sections, finish, loop=False):
    sides = len(sections[0])
    faces = []
    for row in range(len(sections) if loop else len(sections) - 1):
        start = row * sides
        end = (row + 1) % len(sections) * sides
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((start + i, start + j, end + j, end + i))
    if not loop:
        last = (len(sections) - 1) * sides
        faces.extend((tuple(reversed(range(sides))), tuple(range(last, last + sides))))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(sum(sections, []), [], faces)
    geometry = bmesh.new()
    geometry.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(geometry, faces=geometry.faces)
    geometry.to_mesh(mesh)
    geometry.free()
    for face in mesh.polygons:
        face.use_smooth = True
    mesh.set_sharp_from_angle(angle=.47)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(finish)


loft("Faceted collar", [section(*station) for station in (
    (2.17, .90, True), (2.01, 1.04, True), (1.65, 1.04, True),
    (1.52, .81), (1.34, .81), (1.28, .96), (1.04, .96),
    (.94, .83), (.79, .83), (.70, .94), (.49, .95), (.25, .91),
)], steel)

# Wide blends at each end soften the outline of the six decorative windows.
for i in range(6):
    center = tau * (i + .5) / 6.0
    ribs = []
    for depth, width, radius in ((.50, .36, .93), (.22, .32, .98),
                                 (.02, .22, .98), (-1.33, .17, 1.0),
                                 (-1.66, .26, 1.02), (-1.87, .34, 1.02)):
        angles = [center + width * offset for offset in (-1, -.76, 0, .76, 1)]
        outside = [point(angle, radius if j not in (0, 4) else radius - .027, depth)
                   for j, angle in enumerate(angles)]
        inside = [point(angle, .79, depth) for angle in reversed(angles)]
        ribs.append(outside + inside)
    loft("Window rib", ribs, steel)

loft("Dark backing", [section(.49, .40), section(-1.75, .40)], shadow)
loft("Front lip", [section(depth, radius) for depth, radius in (
    (-1.64, 1.02), (-1.74, 1.04), (-1.99, 1.04), (-2.11, .98),
    (-2.11, .82), (-2.02, .76), (-1.71, .79), (-1.64, .86),
)], trim, loop=True)
loft("Front inset", [section(-1.78, .78), section(-1.83, .78)], shadow)

bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name("compensator.glb")),
                          export_format="GLB", export_animations=False)
