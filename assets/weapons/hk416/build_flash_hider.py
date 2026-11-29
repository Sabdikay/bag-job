"""Export a decorative flash hider for the Bag Job HK416 viewmodel."""

from math import cos, pi, sin, tau
from pathlib import Path

import bpy


bpy.ops.wm.read_factory_settings(use_empty=True)
ART_SCALE = .017


def material(name, color, metallic, roughness):
    finish = bpy.data.materials.new(name)
    if finish.node_tree is None:
        finish.use_nodes = True
    shader = finish.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    return finish


steel = material("Matte charcoal", (.043, .047, .052), .58, .53)
edge = material("Slot edge", (.064, .069, .074), .56, .48)
black = material("Pocket shadow", (.008, .010, .012), .09, .76)


def cylinder(name, radius, length, depth, finish, bevel=.04, x=0, y=0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=radius * ART_SCALE,
                                       depth=length * ART_SCALE,
                                       location=(x * ART_SCALE, -depth * ART_SCALE, y * ART_SCALE),
                                       rotation=(pi / 2, 0, 0))
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(finish)
    for face in obj.data.polygons:
        face.use_smooth = len(face.vertices) == 4
    if bevel:
        modifier = obj.modifiers.new("Edge bevel", "BEVEL")
        modifier.width = bevel * ART_SCALE
        modifier.segments = 2
        modifier.harden_normals = True
        bpy.ops.object.modifier_apply(modifier=modifier.name)


def port_outline(half_width, half_height, radius):
    points = []
    for x, y, start in ((1, 1, 0), (-1, 1, pi / 2), (-1, -1, pi), (1, -1, pi * 1.5)):
        for step in range(5):
            angle = start + step * pi / 8
            points.append((x * (half_width - radius) + cos(angle) * radius,
                           y * (half_height - radius) + sin(angle) * radius))
    return points


def port(angle, depth):
    def project(u, v, radius):
        return (cos(angle + u) * radius * ART_SCALE, -(depth + v) * ART_SCALE,
                sin(angle + u) * radius * ART_SCALE)

    outer = [project(u, v, .934) for u, v in port_outline(.33, .241, .079)]
    inner = [project(u, v, .936) for u, v in port_outline(.287, .210, .071)]
    count = len(outer)
    faces = []
    for i in range(count):
        j = (i + 1) % count
        faces.append((i, j, j + count, i + count))
    for i in range(count):
        faces.append((count * 2, count + i, count + (i + 1) % count))
    data = bpy.data.meshes.new("Rounded pocket")
    data.from_pydata(outer + inner + [project(0, 0, .936)], [], faces)
    data.materials.append(edge)
    data.materials.append(black)
    for face in data.polygons:
        face.material_index = int(face.index >= count)
        face.use_smooth = True
    obj = bpy.data.objects.new("Rounded pocket", data)
    bpy.context.collection.objects.link(obj)


cylinder("Rear shoulder", .81, .40, 1.92, steel, .11)
cylinder("Case", .918, 2.57, .42, steel, .11)
for side in range(6):
    for depth in (-.57, -.02, .53, 1.08):
        port(tau * (side + .5) / 6, depth)

cylinder("Collar", .96, .69, -1.15, steel, .055)
for depth in (-.91, -1.09, -1.27):
    cylinder("Collar rib", 1.025, .112, depth, steel, .035)
cylinder("Front plate", 1.056, .22, -1.55, steel, .060)
cylinder("Center inset", .43, .016, -1.666, black, 0)
for i in range(8):
    angle = tau * i / 8
    cylinder("Face pocket", .109, .014, -1.664, black, 0,
             x=.735 * cos(angle), y=.735 * sin(angle))

# Bake one mesh with three material surfaces for the view and world copies.
bpy.ops.object.select_all(action="SELECT")
bpy.context.view_layer.objects.active = bpy.data.objects["Case"]
bpy.ops.object.join()
bpy.context.object.name = "Housing"
bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name("flash_hider.glb")),
                          export_format="GLB", export_animations=False)
