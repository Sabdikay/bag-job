"""Build the Remington 870, its shell and its optional game meshes."""

from math import cos, copysign, pi, sin
from pathlib import Path
from random import Random

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.geometry import tessellate_polygon


OUTPUT = Path(__file__).resolve().parents[1]
SCALE = 0.00079
ORIGIN = (380, 552)
WEAPON_SCALE = 0.92


def point(column, row, side=0):
    return (side * SCALE, (column - ORIGIN[0]) * SCALE, (ORIGIN[1] - row) * SCALE)


def grain_image():
    size = 128
    rng = Random(870)
    heights = [rng.random() for _ in range(size * size)]

    def height(x, y):
        return heights[(y % size) * size + (x % size)]

    pixels = []
    for y in range(size):
        for x in range(size):
            dx = (height(x - 1, y) - height(x + 1, y)) * 0.24
            dy = (height(x, y - 1) - height(x, y + 1)) * 0.24
            normal = Vector((dx, dy, 1)).normalized()
            pixels.extend((*[value * 0.5 + 0.5 for value in normal], 1.0))
    image = bpy.data.images.new("Molded surface grain", width=size, height=size, alpha=False)
    image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(pixels)
    image.pack()
    return image


def material(name, color, roughness, metallic=0, grain=None, strength=0.0):
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    result.diffuse_color = (*color, 1)
    if grain:
        texture = result.node_tree.nodes.new("ShaderNodeTexImage")
        texture.image = grain
        normal = result.node_tree.nodes.new("ShaderNodeNormalMap")
        normal.inputs["Strength"].default_value = strength
        result.node_tree.links.new(texture.outputs["Color"], normal.inputs["Color"])
        result.node_tree.links.new(normal.outputs["Normal"], shader.inputs["Normal"])
    return result


def mesh(name, vertices, faces, finish=None, smooth=False):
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
    for face in data.polygons:
        face.use_smooth = smooth
    return obj


def finish_surface(obj, bevel_width=0.0, grain_size=0.032):
    bpy.context.view_layer.objects.active = obj
    if bevel_width:
        bevel = obj.modifiers.new("Edge radii", "BEVEL")
        bevel.width = bevel_width
        bevel.segments = 3
        bevel.limit_method = "ANGLE"
        bevel.angle_limit = 0.38
        bevel.harden_normals = True
        bpy.ops.object.modifier_apply(modifier=bevel.name)
    uv = obj.data.uv_layers.new(name="Surface")
    for face in obj.data.polygons:
        normal = face.normal
        normal_axis = max(range(3), key=lambda axis: abs(normal[axis]))
        u, v = ((1, 2), (0, 2), (1, 0))[normal_axis]
        for index in face.loop_indices:
            vertex = obj.data.vertices[obj.data.loops[index].vertex_index].co
            uv.data[index].uv = (vertex[u] / grain_size, vertex[v] / grain_size)
    triangulate = obj.modifiers.new("Game triangles", "TRIANGULATE")
    triangulate.keep_custom_normals = True
    bpy.ops.object.modifier_apply(modifier=triangulate.name)
    return obj


def loft(name, sections, finish, exponent=1.0, count=48):
    """Each section is column, top row, bottom row, half width, and optional rake."""
    vertices = []
    for column, top, bottom, width, *rake in sections:
        for i in range(count):
            angle = i * 2 * pi / count
            cross = copysign(abs(cos(angle)) ** exponent, cos(angle))
            height = copysign(abs(sin(angle)) ** exponent, sin(angle))
            vertices.append(point(column + (rake[0] * height if rake else 0),
                                  (top + bottom) / 2 + height * (bottom - top) / 2, width * cross))
    faces = [tuple(range(count - 1, -1, -1))]
    for j in range(len(sections) - 1):
        for i in range(count):
            a = j * count + i
            b = j * count + (i + 1) % count
            faces.append((a, b, b + count, a + count))
    faces.append(tuple(range(len(vertices) - count, len(vertices))))
    obj = mesh(name, vertices, faces, finish, True)
    obj.data.polygons[0].use_smooth = False
    obj.data.polygons[-1].use_smooth = False
    return obj


def outline(name, profile, inner, outer, finish=None, bevel=0):
    """Extrude a side outline. A callable face depth can follow a stock surface."""
    vertices = []
    for side in (inner, outer):
        vertices.extend(point(x, y, side(x, y) if callable(side) else side) for x, y in profile)
    count = len(profile)
    faces = [tuple(range(count - 1, -1, -1)), tuple(range(count, count * 2))]
    for i in range(count):
        j = (i + 1) % count
        faces.append((i, j, j + count, i + count))
    return finish_surface(mesh(name, vertices, faces, finish), bevel) if finish else mesh(name, vertices, faces)


def capsule(left, right, center, radius):
    return [(end + cos(angle) * radius, center + sin(angle) * radius)
            for end, first in ((right, -pi / 2), (left, pi / 2))
            for angle in [first + i * pi / 16 for i in range(17)]]


def cut(obj, cutter):
    bpy.context.view_layer.objects.active = obj
    modifier = obj.modifiers.new("Cosmetic recess", "BOOLEAN")
    modifier.object = cutter
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.data.objects.remove(cutter, do_unlink=True)


def bore(obj, axis_center, radius, x_start, x_end):
    cutter = loft("Recess cutter", [(x_start, axis_center - radius, axis_center + radius, radius),
                                   (x_end, axis_center - radius, axis_center + radius, radius)], None)
    cut(obj, cutter)


def stock_panel(side, stock, finish):
    profile = [(282, 646), (298, 633), (316, 620), (335, 606), (356, 595), (382, 583),
               (406, 573), (415, 586), (395, 602), (375, 615), (363, 628), (353, 644),
               (347, 659), (342, 673), (326, 670), (306, 666), (299, 656)]

    def contact(x, y, lift):
        origin = Vector(point(x, y, side * 40))
        hit, location, _, _ = stock.ray_cast(origin, Vector((-side, 0, 0)))
        return location.x / SCALE + side * lift if hit else side * 14

    path = [Vector((x, y, 0)) for x, y in profile]
    faces = tessellate_polygon([path])
    for _ in range(4):
        midpoints = {}

        def midpoint(a, b):
            edge = tuple(sorted((a, b)))
            if edge not in midpoints:
                midpoints[edge] = len(path)
                path.append((path[a] + path[b]) / 2)
            return midpoints[edge]

        refined = []
        for a, b, c in faces:
            ab, bc, ca = midpoint(a, b), midpoint(b, c), midpoint(c, a)
            refined.extend(((a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca)))
        faces = refined
    vertices = [point(p.x, p.y, contact(p.x, p.y, 0.48)) for p in path]
    panel = mesh("Grip texture", vertices, faces, finish, True)
    for face in panel.data.polygons:
        if face.normal.x * side < 0:
            face.flip()
    finish_surface(panel, grain_size=0.015)


def pin(name, column, row, radius, side, finish):
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=radius * SCALE, depth=1.4 * SCALE,
                                      location=point(column, row, side), rotation=(0, pi / 2, 0))
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(finish)
    return finish_surface(obj, 0.00035)


def build_weapon():
    grain = grain_image()
    steel = material("Satin blued steel", (0.052, 0.058, 0.065), 0.52, 0.62, grain, 0.12)
    receiver_finish = material("Bead blasted receiver", (0.052, 0.056, 0.060), 0.66, 0.45, grain, 0.23)
    bolt_finish = material("Dark machined surface", (0.082, 0.086, 0.084), 0.44, 0.6)
    recess = material("Recess", (0.007, 0.008, 0.009), 0.9)
    plastic = material("Textured black polymer", (0.031, 0.034, 0.038), 0.85, 0, grain, 0.48)
    stipple = material("Grip stipple", (0.023, 0.026, 0.029), 0.89, 0, grain, 0.78)
    rubber = material("Matte recoil pad", (0.019, 0.021, 0.023), 0.96, 0, grain, 0.42)
    sight_face = material("Sight face", (0.15, 0.154, 0.147), 0.7, 0.15)

    stock = loft("Stock", [(34, 609, 758, 16, 9), (42, 606, 755, 23, 10),
        (58, 604, 749, 26, 8), (96, 599, 733, 28), (159, 591, 705, 26),
        (230, 582, 679, 23), (267, 578, 668, 21), (287, 576, 667, 21),
        (299, 576, 670, 22), (308, 579, 678, 22), (321, 583, 682, 23),
        (336, 582, 685, 22), (344, 581, 686, 19), (349, 580, 680, 21),
        (356, 578, 658, 23), (368, 572, 641, 22), (382, 565, 627, 20),
        (399, 558, 616, 19), (419, 551, 608, 19), (444, 543, 605, 21),
        (450, 543, 604, 20)], plastic, 0.50)
    finish_surface(stock)
    bpy.context.view_layer.update()
    for side in (-1, 1):
        stock_panel(side, stock, stipple)
    finish_surface(loft("Rubber pad", [(17, 613, 758, 15, 9), (20, 608, 763, 20, 9),
        (26, 607, 763, 23, 9), (34, 607, 760, 24, 9), (38, 607, 759, 23, 9)], rubber, 0.40))
    finish_surface(loft("Pad seam", [(36, 607, 760, 23, 9), (40, 607, 759, 23, 10),
        (42, 607, 758, 22, 10)], stipple, 0.44))
    outline("Rear sling stud", [(124, 721), (131, 719), (138, 728), (138, 733), (132, 736),
        (128, 732)], -4, 4, steel, 0.001)

    receiver = loft("Receiver", [(433, 547, 604, 20), (439, 545, 605, 22), (451, 541, 605, 24),
        (474, 534, 604, 25), (498, 529, 604, 25), (531, 528, 604, 25),
        (657, 527, 604, 25), (681, 527, 604, 25), (686, 529, 601, 23)], receiver_finish, 0.26, 64)
    cut(receiver, outline("Ejection cutter", capsule(589, 650, 550, 16), 16, 40))
    cut(receiver, outline("Loading cutter", [(520, 597), (638, 597), (633, 610), (520, 610)], -13, 13))
    finish_surface(receiver, 0.00075)
    outline("Ejection backing", capsule(589, 650, 550, 15), 15.5, 17.2, recess)
    outline("Loading recess", [(521, 595), (636, 595), (634, 596), (521, 596)], -12, 12, recess)
    cover = outline("PortCover", capsule(587, 651, 551, 9), 17.0, 23.8, bolt_finish, 0.0012)
    outline("Cover relief", capsule(596, 647, 555, 1.4), 23.6, 24.1, steel).parent = cover
    for side in (-1, 1):
        for column, row in ((460, 586), (525, 587)):
            pin("Receiver pin", column, row, 3.8, side * 24.0, steel)
            pin("Pin center", column, row, 1.7, side * 25.0, recess)

    guard = outline("Rounded trigger guard", [(438, 601), (565, 600), (568, 605), (550, 613),
        (531, 626), (513, 636), (494, 641), (473, 641), (455, 637), (448, 630),
        (445, 617)], -10, 10, plastic)
    cut(guard, outline("Guard opening", [(469, 609), (483, 605), (503, 605), (512, 609),
        (515, 617), (510, 625), (497, 633), (481, 637), (467, 635), (459, 631),
        (455, 625), (457, 617)], -15, 15))
    finish_surface(guard, 0.0018)
    outline("Trigger", [(473, 604), (482, 606), (476, 610), (471, 617), (470, 623),
        (473, 632), (468, 629), (465, 623), (465, 616), (468, 609)], -3.0, 3.0, steel, 0.0014)
    for side in (-1, 1):
        pin("Safety button", 537, 607, 3.7, side * 11, steel)

    barrel = loft("Tapered barrel", [(679, 531, 567, 19), (704, 531, 565, 18), (754, 532, 563, 15.5),
        (875, 533, 559, 13), (1030, 533, 558, 12.7), (1258, 531, 558, 13.5),
        (1266, 532, 557, 13.0), (1271, 535, 554, 10.8)], steel, count=64)
    bore(barrel, 544.5, 8.7, 1252, 1273)
    finish_surface(barrel, 0.00045)
    finish_surface(loft("Muzzle recess", [(1251, 535.8, 553.2, 8.7), (1252.5, 535.8, 553.2, 8.7)], recess))
    finish_surface(loft("Magazine tube", [(678, 565, 600, 16), (1039, 564, 600, 17),
        (1050, 565, 601, 17), (1055, 570, 596, 13)], steel))
    finish_surface(loft("End cap", [(1045, 562, 604, 20), (1046, 562, 604, 20),
        (1048, 566, 600, 17), (1053, 565, 600, 18), (1061, 568, 597, 15),
        (1067, 574, 591, 10)], receiver_finish))
    swivel = outline("Front sling eye", capsule(1065, 1070, 584, 5), -3.2, 3.2, steel)
    cut(swivel, outline("Eye opening", capsule(1068, 1070, 584, 2.3), -5, 5))
    finish_surface(swivel, 0.00055)

    pump = bpy.data.objects.new("Pump", None)
    bpy.context.collection.objects.link(pump)
    sections = [(814, 564, 607, 21), (819, 557, 612, 25), (827, 556, 612, 27),
                (843, 556, 611, 27)]
    for crest in range(847, 1014, 8):
        sections.extend([(crest, 557.4, 607, 25.0), (crest + 2, 556, 611, 27.0),
                         (crest + 5, 556, 611, 27.0), (crest + 7, 557.4, 607, 25.0)])
    sections.extend([(1018, 556, 611, 27), (1034, 555, 611, 27), (1040, 557, 609, 25),
                     (1044, 562, 605, 22)])
    fore_end = loft("Ribbed fore-end", sections, plastic, 0.68, 40)
    bore(fore_end, 582, 19.3, 811, 1047)
    bore(fore_end, 544.5, 22.0, 811, 1047)
    finish_surface(fore_end, 0.00038).parent = pump

    outline("Rear sight ramp", [(692, 532), (695, 527), (708, 526), (719, 530), (724, 533)], -7, 7, steel, 0.001)
    rear = outline("Notched rear sight", [(698, 529), (702, 524), (706, 519), (710, 524),
        (714, 529), (714, 533), (698, 533)], -5, 5, steel)
    cut(rear, outline("Sight notch", [(696, 515), (716, 515), (716, 524), (696, 524)], -1.45, 1.45))
    finish_surface(rear, 0.00044)
    outline("Front sight ramp", [(1167, 533), (1214, 526), (1233, 524), (1254, 525),
        (1263, 533)], -6.4, 6.4, steel, 0.0010)
    outline("Front sight blade", [(1222, 525), (1223, 517), (1239, 517), (1244, 521),
        (1244, 526)], -1.8, 1.8, sight_face, 0.00065)


def build_shell():
    hull = material("Red shell hull", (0.39, 0.027, 0.017), 0.62)
    brass = material("Satin shell base", (0.48, 0.29, 0.098), 0.39, 0.66)
    cap = material("Crimp", (0.24, 0.012, 0.008), 0.74)
    # The game casing system uses a vertical cylinder with its base below the origin.
    for name, sections, finish in (
        ("Hull", [(351, 541, 563, 11), (402, 541, 563, 11), (411, 543, 561, 9)], hull),
        ("Base", [(337, 541, 563, 11), (338, 539.7, 564.3, 12.3), (343, 539.7, 564.3, 12.3),
                  (345, 541, 563, 11), (355, 541, 563, 11), (358, 542, 562, 10)], brass),
        ("Crimp", [(409, 543, 561, 9), (412, 544, 560, 8)], cap),
    ):
        obj = finish_surface(loft(name, sections, finish, count=28))
        obj.rotation_euler.x = pi / 2


def build_moe_fore_end():
    polymer = material("Molded charcoal polymer", (0.037, 0.040, 0.043), 0.87, 0, grain_image(), 0.55)
    sections = [(802, 555, 606, 22, 6), (810, 546, 618, 27, 4), (816, 543, 621, 29, 2),
                (822, 543, 621, 29), (832, 544, 614, 27.6), (842, 544, 615, 27.6),
                (1005, 544, 615, 27.6), (1024, 543, 615, 28), (1034, 542, 620, 29),
                (1040, 543, 621, 29), (1043, 549, 616, 26)]
    fore_end = loft("MOE fore-end", sections, polymer, 0.44, 56)
    # Clear the other visible meshes throughout the animated travel.
    bore(fore_end, 582, 19.8, 795, 1047)
    bore(fore_end, 544.5, 22.8, 795, 1047)
    for left, right in ((850, 879), (906, 936), (965, 995)):
        cut(fore_end, outline("Side slot cutter", capsule(left, right, 562.5, 5.4), -36, 36))
    for groove in (863, 894, 925, 956, 987):
        profile = [(groove - 5, 626), (groove - 4, 616), (groove - 2, 609), (groove, 606),
                   (groove + 2, 606), (groove + 2, 611), (groove + 4, 617), (groove + 7, 626)]
        cut(fore_end, outline("Grip flute cutter", profile, -32, 32))
    finish_surface(fore_end, 0.00055, grain_size=0.030)


def build_shell_carrier():
    polymer = material("Carrier polymer", (0.025, 0.028, 0.031), 0.85)
    plate_finish = material("Carrier backing", (0.035, 0.038, 0.041), 0.70, 0.18)

    bpy.ops.mesh.primitive_cube_add(size=1, location=(-0.002, 0, 0))
    plate = bpy.context.object
    plate.name = "Rounded backing plate"
    plate.dimensions = (0.008, 0.139, 0.039)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    plate.data.materials.append(plate_finish)
    finish_surface(plate, 0.0026)

    # The curved clips are separate exterior details with an opening toward the left.
    for index in range(5):
        center = (index - 2) * 0.026
        vertices = []
        for step in range(25):
            angle = (2.0 * step / 24.0 - 1.0) * (pi * 0.81)
            for radius, height in ((0.0093, -0.011), (0.0126, -0.011), (0.0126, 0.011), (0.0093, 0.011)):
                vertices.append((-0.015 + radius * cos(angle), center + radius * sin(angle), height))
        faces = [(3, 2, 1, 0)]
        for step in range(24):
            base = step * 4
            for side in range(4):
                neighbor = (side + 1) % 4
                faces.append((base + side, base + neighbor, base + neighbor + 4, base + side + 4))
        faces.append((96, 97, 98, 99))
        clip = mesh("Rounded shell clip", vertices, faces, polymer, smooth=True)
        finish_surface(clip, 0.00075)


def size_weapon():
    # Set the overall proportions and add width to the stock, receiver and fore-end.
    # The barrel and tube share the same vertical and lateral scale to stay round.
    widths = {}
    for width, parts in (
        (1.38, ("Stock", "Grip texture", "Rubber pad", "Pad seam")),
        (1.40, ("Receiver", "Ejection backing", "PortCover", "Cover relief", "Receiver pin", "Pin center")),
        (1.44, ("Ribbed fore-end", "MOE fore-end", "End cap", "Front sling eye")),
    ):
        widths.update(dict.fromkeys(parts, width))
    bpy.context.view_layer.update()
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        width = widths.get(obj.name.partition(".")[0], 1.16)
        world_scale = Matrix.Diagonal((width * WEAPON_SCALE, 1.035 * WEAPON_SCALE, 1.16 * WEAPON_SCALE, 1.0))
        obj.data.transform(obj.matrix_world.inverted() @ world_scale @ obj.matrix_world)


def export(name):
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT / name), export_format="GLB",
                              export_materials="EXPORT", export_tangents=True)


bpy.ops.wm.read_factory_settings(use_empty=True)
build_weapon()
size_weapon()
export("remington_870.glb")
bpy.ops.wm.read_factory_settings(use_empty=True)
build_shell()
export("shell.glb")
bpy.ops.wm.read_factory_settings(use_empty=True)
build_moe_fore_end()
size_weapon()
export("moe_fore_end.glb")
bpy.ops.wm.read_factory_settings(use_empty=True)
build_shell_carrier()
export("shell_carrier.glb")
