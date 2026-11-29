"""Build the Bag Job AA-12 exterior. Run with Blender --background --python."""

from math import cos, pi, sin
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector


OUTPUT = Path(__file__).resolve().parents[1] / "aa12.glb"


def material(name, rgb, roughness, metal=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    surface = mat.node_tree.nodes.get("Principled BSDF")
    surface.inputs["Base Color"].default_value = (*rgb, 1.0)
    surface.inputs["Roughness"].default_value = roughness
    surface.inputs["Metallic"].default_value = metal
    return mat


def model_point(x, y, z):
    return (x, -z, y)


def mesh(name, vertices, faces, finish):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    editable = bmesh.new()
    editable.from_mesh(data)
    bmesh.ops.recalc_face_normals(editable, faces=list(editable.faces))
    editable.to_mesh(data)
    editable.free()
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    if finish:
        data.materials.append(finish)
    return obj


def apply(obj, modifier):
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def round_edges(obj, width, edge_finish=None):
    if width > 0.0:
        radius = obj.modifiers.new("Rounded edges", "BEVEL")
        radius.width = width
        radius.segments = 3
        radius.angle_limit = 0.30
        if edge_finish:
            obj.data.materials.append(edge_finish)
            radius.material = len(obj.data.materials) - 1
        apply(obj, radius)
    for face in obj.data.polygons:
        face.use_smooth = True
    normals = obj.modifiers.new("Face-weighted normals", "WEIGHTED_NORMAL")
    apply(obj, normals)
    return obj


def panel(name, outline, sides, finish=None, radius=0.0, edge_finish=None):
    count = len(outline)
    rings = [model_point(x, y, z) for x in sides for z, y in outline]
    faces = [tuple(reversed(range(count))), tuple(range(count, 2 * count))]
    for index in range(count):
        following = (index + 1) % count
        faces.append((index, following, following + count, index + count))
    part = mesh(name, rings, faces, finish)
    return round_edges(part, radius, edge_finish) if finish else part


def recess(obj, outline, sides):
    cutter = panel("Recess cutter", outline, sides)
    boolean = obj.modifiers.new("Recess", "BOOLEAN")
    boolean.object = cutter
    boolean.operation = "DIFFERENCE"
    apply(obj, boolean)
    bpy.data.objects.remove(cutter, do_unlink=True)


def round_rect(z0, z1, y0, y1, radius):
    points = []
    corners = ((z1 - radius, y1 - radius), (z0 + radius, y1 - radius),
               (z0 + radius, y0 + radius), (z1 - radius, y0 + radius))
    for corner, (z, y) in enumerate(corners):
        for step in range(5):
            angle = pi * (corner + step / 4) / 2
            points.append((z + radius * cos(angle), y + radius * sin(angle)))
    return points


def lathe(name, center, axis, rings, finish, closed=False, segments=64):
    origin = Vector(model_point(*center))
    direction = Vector(model_point(*axis)).normalized()
    tangent = direction.cross(Vector((0.0, 0.0, 1.0))).normalized()
    bitangent = direction.cross(tangent)
    vertices = [origin + direction * offset + radius * (tangent * cos(i * 2 * pi / segments)
                + bitangent * sin(i * 2 * pi / segments))
                for offset, radius in rings for i in range(segments)]
    faces = []
    for ring in range(len(rings) if closed else len(rings) - 1):
        next_ring = (ring + 1) % len(rings)
        for i in range(segments):
            j = (i + 1) % segments
            faces.append((ring * segments + i, ring * segments + j,
                          next_ring * segments + j, next_ring * segments + i))
    if not closed:
        faces.extend((tuple(reversed(range(segments))), tuple(range(len(vertices) - segments, len(vertices)))))
    return round_edges(mesh(name, vertices, faces, finish), 0.0)


def pivot(name, point):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.location = model_point(*point)
    return obj


def attach(obj, parent):
    bpy.context.view_layer.update()
    world = obj.matrix_world.copy()
    obj.parent = parent
    obj.matrix_world = world


def markings(side, finish):
    label = bpy.data.curves.new("AA12 lettering", "FONT")
    label.body = "AA12"
    label.align_x = "CENTER"
    label.align_y = "CENTER"
    label.size = 0.056
    label.space_character = 1.03
    label.resolution_u = 5
    label.offset = 0.00065
    obj = bpy.data.objects.new("AA12 stock marking", label)
    bpy.context.collection.objects.link(obj)
    obj.location = model_point(side * 0.0472, -0.001, 0.234)
    obj.rotation_euler = Matrix(((0, 0, side), (side, 0, 0), (0, 1, 0))).to_euler()
    label.materials.append(finish)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.convert(target="MESH")


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    polymer = material("Matte charcoal polymer", (0.032, 0.036, 0.038), 0.86)
    polymer_edge = material("Light wear on polymer edges", (0.043, 0.047, 0.049), 0.80)
    inlet = material("Molded recess", (0.021, 0.024, 0.026), 0.88)
    rubber = material("Textured black", (0.022, 0.024, 0.025), 0.91)
    drum = material("Black drum", (0.025, 0.028, 0.030), 0.62, 0.12)
    drum_edge = material("Drum lip", (0.047, 0.051, 0.053), 0.55, 0.25)
    steel = material("Dark gunmetal", (0.063, 0.069, 0.075), 0.46, 0.71)
    worn = material("Worn gunmetal edges", (0.112, 0.116, 0.119), 0.42, 0.68)
    shade = material("Dark recess", (0.010, 0.011, 0.012), 0.87)
    letter = material("Muted gray lettering", (0.069, 0.074, 0.076), 0.87)

    body = panel("Receiver", [
        (0.335, 0.047), (-0.500, 0.047), (-0.514, 0.042), (-0.522, 0.029),
        (-0.522, -0.020), (-0.514, -0.032), (-0.499, -0.036), (-0.175, -0.053),
        (-0.108, -0.065), (0.010, -0.067), (0.039, -0.063), (0.052, -0.052),
        (0.064, -0.040), (0.086, -0.035), (0.112, -0.038), (0.334, -0.100),
        (0.345, -0.095), (0.348, 0.037),
    ], (-0.047, 0.047), polymer, 0.009, polymer_edge)
    inset = round_rect(-0.471, -0.236, -0.022, 0.023, 0.009)
    for side in (-1, 1):
        recess(body, inset, (side * 0.039, side * 0.059))
        panel("Recess liner", inset, (side * 0.039, side * 0.040), inlet)
        markings(side, letter)
        for y, z in ((-0.010, 0.320), (0.001, -0.504), (-0.004, -0.213), (-0.047, -0.075)):
            lathe("Molded-in fastener", (side * 0.047, y, z), (side, 0, 0),
                  [(-0.0010, 0.0055), (0.0006, 0.0055), (0.0012, 0.0044)], steel, segments=16)
            panel("Fastener slot", round_rect(z - 0.0032, z + 0.0032, y - 0.00055,
                  y + 0.00055, 0.0004), (side * 0.0482, side * 0.0484), shade)

    port = round_rect(-0.197, -0.084, -0.023, 0.016, 0.006)
    recess(body, port, (0.019, 0.059))
    round_edges(body, 0.0)
    panel("Ejection port recess", port, (0.019, 0.020), shade)
    panel("Port lower lip", round_rect(-0.194, -0.088, -0.022, -0.017, 0.0025),
          (0.030, 0.044), steel, 0.001)
    cover_pivot = pivot("PortCoverPivot", (0, 0, 0))
    cover = panel("Visible port cover", round_rect(-0.186, -0.096, -0.014, 0.010, 0.005),
                  (0.026, 0.034), steel, 0.002, worn)
    attach(cover, cover_pivot)
    catch = panel("Port cover latch", round_rect(-0.151, -0.109, -0.007, 0.006, 0.003),
                  (0.033, 0.037), worn, 0.001)
    attach(catch, cover_pivot)

    panel("Butt pad", [(0.332, 0.043), (0.344, 0.047), (0.356, 0.040), (0.358, -0.088),
          (0.351, -0.102), (0.333, -0.103)], (-0.043, 0.043), rubber, 0.006)
    panel("Curved pistol grip", [(0.040, -0.057), (0.025, -0.079), (0.026, -0.102),
          (0.041, -0.125), (0.054, -0.157), (0.062, -0.179), (0.056, -0.194), (0.023, -0.204),
          (0.009, -0.198), (0.006, -0.184), (-0.004, -0.156), (-0.024, -0.129),
          (-0.032, -0.112), (-0.031, -0.087), (-0.019, -0.064)], (-0.029, 0.029), polymer, 0.010)
    for side in (-1, 1):
        panel("Grip texture insert", [(0.022, -0.097), (0.039, -0.129), (0.053, -0.173),
              (0.047, -0.187), (0.023, -0.195), (0.015, -0.184), (0.002, -0.152),
              (-0.017, -0.127), (-0.022, -0.112), (-0.019, -0.098)],
              (side * 0.025, side * 0.0295), rubber, 0.002)

    panel("Swept trigger guard", [(0.025, -0.190), (0.006, -0.197), (-0.058, -0.214),
          (-0.083, -0.218), (-0.093, -0.212), (-0.097, -0.200), (-0.096, -0.065),
          (-0.086, -0.065), (-0.087, -0.200), (-0.084, -0.207), (-0.077, -0.210),
          (-0.055, -0.205), (0.004, -0.190), (0.020, -0.186)], (-0.012, 0.012), steel, 0.002, worn)
    panel("Trigger silhouette", [(-0.051, -0.064), (-0.043, -0.077), (-0.040, -0.093),
          (-0.045, -0.104), (-0.056, -0.109), (-0.059, -0.105), (-0.052, -0.099),
          (-0.051, -0.086), (-0.059, -0.069)], (-0.008, 0.008), steel, 0.002)

    magazine_center = (0, -0.137, -0.160)
    magazine = pivot("MagazinePivot", magazine_center)
    drum_shell = lathe("Rounded drum", magazine_center, (0, 0, 1),
                       [(-0.049, 0.077), (-0.047, 0.089), (-0.042, 0.097),
                        (-0.033, 0.101), (0.030, 0.101), (0.037, 0.099),
                        (0.044, 0.095), (0.048, 0.088), (0.049, 0.079)], drum)
    attach(drum_shell, magazine)
    for side in (-1, 1):
        axis = (0, 0, side)
        rim = lathe("Drum case seam", magazine_center, axis,
                    [(0.033, 0.099), (0.035, 0.102), (0.038, 0.102), (0.040, 0.098)],
                    drum_edge, closed=True)
        attach(rim, magazine)
        hub = lathe("Recessed drum face", magazine_center, axis,
                    [(0.048, 0.072), (0.050, 0.070), (0.052, 0.035), (0.054, 0.027)],
                    drum_edge)
        attach(hub, magazine)
        for index in range(6):
            angle = index * pi / 3
            center = (0.058 * cos(angle), -0.137 + 0.058 * sin(angle), -0.160 + side * 0.051)
            pin = lathe("Flush drum fastener", center, axis,
                        [(-0.002, 0.0043), (0.001, 0.0043), (0.002, 0.0035)],
                        steel, segments=16)
            attach(pin, magazine)
    neck = panel("Drum neck", round_rect(-0.201, -0.118, -0.091, -0.039, 0.009),
                 (-0.033, 0.033), drum, 0.005)
    attach(neck, magazine)

    lathe("Exposed barrel", (0, -0.003, -0.515), (0, 0, -1),
          [(-0.017, 0.016), (-0.004, 0.016), (0.003, 0.013), (0.143, 0.013),
           (0.149, 0.011), (0.149, 0.0082), (0.144, 0.0075), (-0.017, 0.0075)],
          steel, closed=True)
    lathe("Muzzle shadow", (0, -0.003, -0.631), (0, 0, -1),
          [(-0.001, 0.0081), (0.001, 0.0081)], shade)

    for side in (-1, 1):
        front = [(-0.520, 0.032), (-0.518, 0.110), (-0.513, 0.121),
                 (-0.505, 0.119), (-0.488, 0.051), (-0.489, 0.039)]
        panel("Front sight wing", front, (side * 0.010, side * 0.018), steel, 0.002, worn)
        back = [(0.018, 0.042), (0.015, 0.071), (0.006, 0.073), (-0.002, 0.118),
                (-0.013, 0.125), (-0.025, 0.121), (-0.039, 0.063), (-0.039, 0.042)]
        panel("Rear sight tower", back, (side * 0.010, side * 0.020), steel, 0.003, worn)
    panel("Front sight blade", [(-0.518, 0.042), (-0.506, 0.042), (-0.510, 0.124),
          (-0.514, 0.124)], (-0.0029, 0.0029), steel, 0.001)
    panel("Rear sight notch floor", [(0.013, 0.048), (0.013, 0.098), (-0.017, 0.098),
          (-0.017, 0.048)], (-0.012, 0.012), steel, 0.001, worn)
    panel("Low sling eye", [(-0.245, 0.045), (-0.253, 0.054), (-0.258, 0.068),
          (-0.266, 0.073), (-0.270, 0.069), (-0.270, 0.056), (-0.277, 0.045),
          (-0.269, 0.045), (-0.265, 0.055), (-0.265, 0.064), (-0.258, 0.052),
          (-0.253, 0.045)], (-0.005, 0.005), steel, 0.0015)

    bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format="GLB", export_cameras=False,
                              export_lights=False, export_animations=False)


if __name__ == "__main__":
    build()
