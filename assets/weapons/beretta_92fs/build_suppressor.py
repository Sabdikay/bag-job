"""Export the exterior Beretta attachment for Bag Job with Blender."""

from math import cos, sin, tau
from pathlib import Path

import bpy


bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, metallic, roughness):
    finish = bpy.data.materials.new(name)
    if not finish.node_tree:
        finish.use_nodes = True
    shader = finish.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    return finish


finishes = [
    material("Graphite anodize", (.039, .044, .052), .64, .48),
    material("Blackened steel rims", (.066, .073, .080), .77, .37),
    material("Dark exterior recesses", (.012, .015, .018), .34, .62),
]

# Profile of the game prop. The face ends in a shallow, shaded depression.
profile = [
    (0, 8.8, 1), (0, 9.45, 1), (1, 10, 1), (5, 10, 1),
    (6, 10.4, 1), (7.5, 11.7, 1), (9, 12.55, 1), (10.5, 12.85, 1),
    (13, 12.85, 1), (14, 12.6, 0), (27, 12.6, 0), (30, 13.0, 0),
    (32, 13.15, 0), (133, 13.15, 0), (135, 13.0, 1), (136, 12.65, 2),
    (137.1, 12.65, 2), (137.8, 13.05, 1), (140, 13.05, 1), (142, 12.7, 1),
    (143.7, 12.0, 1), (144.1, 11.55, 1), (144.1, 5.8, 1), (143.7, 4.9, 1),
    (142.4, 4.4, 2), (141.6, 4.4, 2),
]
segments = 96
vertices = []
for depth, radius, _ in profile:
    for i in range(segments):
        angle = i * tau / segments
        # Shallow cosmetic grip scallops on the rear band.
        grip = max(0.0, cos(12 * angle))
        relief = .34 * grip ** 8 if depth in (14, 27) else 0.0
        size = (radius - relief) * .001
        vertices.append((size * cos(angle), depth * .001, size * sin(angle)))

faces = []
material_indices = []
for i, (_, _, finish) in enumerate(profile[:-1]):
    for j in range(segments):
        k = (j + 1) % segments
        a = i * segments
        b = a + segments
        faces.append((a + j, b + j, b + k, a + k))
        material_indices.append(finish)
faces.append(tuple(reversed(range(len(vertices) - segments, len(vertices)))))
material_indices.append(2)

mesh = bpy.data.meshes.new("Suppressor exterior")
mesh.from_pydata(vertices, [], faces)
for finish in finishes:
    mesh.materials.append(finish)
for polygon, finish in zip(mesh.polygons, material_indices):
    polygon.material_index = finish
    polygon.use_smooth = True
mesh.set_sharp_from_angle(angle=.53)
housing = bpy.data.objects.new("Housing", mesh)
bpy.context.collection.objects.link(housing)
bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name("suppressor.glb")),
                         export_format="GLB", export_animations=False)
