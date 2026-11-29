"""Build the exterior game mesh with Blender: blender -b -P build_model.py."""

import math
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector


OUT = Path(__file__).resolve().parent
# Side-view coordinates from the reference, mapped into the game's weapon space.
SCALE = 0.00034
ORIGIN = Vector((0, 198, -426))
bpy.ops.wm.read_factory_settings(use_empty=True)
parts = {}


def material(name, color, metallic, roughness):
    result = bpy.data.materials.new(name)
    if not result.node_tree:
        result.use_nodes = True
    shader = result.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    return result


silver = material("Satin stainless slide", (.57, .60, .64), .9, .31)
frame_metal = material("Bead-blasted silver frame", (.60, .63, .65), .82, .39)
barrel_metal = material("Polished stainless barrel", (.44, .47, .51), .95, .27)
edge_metal = material("Polished details", (.69, .71, .74), .9, .28)
dark_steel = material("Black oxide controls", (.034, .041, .050), .8, .34)
recess = material("Recesses", (.012, .015, .019), .45, .49)
grip_edge = material("Moulded polymer", (.020, .024, .030), .0, .58)
grip = material("Pebbled polymer", (.022, .026, .032), .0, .63)
safety_red = material("Safety enamel", (.49, .013, .019), .1, .3)
marking = material("Subdued steel markings", (.29, .31, .33), .83, .4)


def texture(name, rgb, normal=False):
    height, width = rgb.shape[:2]
    image = bpy.data.images.new(name, width=width, height=height, alpha=False)
    if normal:
        image.colorspace_settings.name = "Non-Color"
    pixels = np.ones((height, width, 4), dtype=np.float32)
    pixels[:, :, :3] = np.clip(rgb, 0.0, 1.0)
    image.pixels.foreach_set(pixels.ravel())
    image.pack()
    node = grip.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    return node


def texture_grip():
    rng = np.random.default_rng(920)
    y, x = np.mgrid[:512, :512] / 512 * 46
    centers = rng.uniform(.14, .86, (46, 46, 2))
    ix = x.astype(int)
    iy = y.astype(int)
    near = np.full(x.shape, np.inf)
    far = near.copy()
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            center = centers[(iy + dy) % 46, (ix + dx) % 46]
            distance = (x - ix - dx - center[:, :, 0]) ** 2 + (y - iy - dy - center[:, :, 1]) ** 2
            far = np.minimum(far, np.maximum(near, distance))
            near = np.minimum(near, distance)
    grain = rng.normal(0, .012, x.shape)
    relief = (1 - np.exp(-8 * (far - near))) * .62 + grain
    base = .017 + .014 * relief + grain * .08
    shader = grip.node_tree.nodes.get("Principled BSDF")
    albedo = texture("Grip pebble albedo", base[:, :, None] * np.array([.92, 1.0, 1.11]))
    grip.node_tree.links.new(albedo.outputs["Color"], shader.inputs["Base Color"])
    du = np.roll(relief, -1, axis=1) - np.roll(relief, 1, axis=1)
    dv = np.roll(relief, -1, axis=0) - np.roll(relief, 1, axis=0)
    normals = np.stack((-du * 2.6, -dv * 2.6, np.ones(x.shape)), axis=-1)
    normals /= np.linalg.norm(normals, axis=-1, keepdims=True)
    image = texture("Grip pebble normal", normals * .5 + .5, normal=True)
    normal = grip.node_tree.nodes.new("ShaderNodeNormalMap")
    grip.node_tree.links.new(image.outputs["Color"], normal.inputs["Color"])
    grip.node_tree.links.new(normal.outputs["Normal"], shader.inputs["Normal"])


def mesh(part, name, vertices, faces, mat, bevel=0.0):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(data)
    bm.free()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(mat)
    if part is not None:
        parts.setdefault(part, []).append(obj)
    if bevel:
        mod = obj.modifiers.new("Machined edges", "BEVEL")
        mod.width = bevel
        mod.segments = 3 if bevel >= 1.2 else 2
        mod.harden_normals = True
    return obj


def loft(part, name, rings, mat, bevel=0.0):
    size = len(rings[0])
    faces = [tuple(reversed(range(size)))]
    for index in range(len(rings) - 1):
        current = index * size
        faces.extend((current + i, current + (i+1) % size, current + (i+1) % size + size, current + i + size)
                     for i in range(size))
    faces.append(tuple(range((len(rings) - 1) * size, len(rings) * size)))
    return mesh(part, name, sum(rings, []), faces, mat, bevel)


def panel(part, name, outline, left, right, mat, bevel=0.0):
    return loft(part, name, [[(x, station, -height) for station, height in outline]
                            for x in (left, right)], mat, bevel)


def section(part, name, cross_sections, mat, bevel=0.0):
    return loft(part, name, [[(x, station, -height) for x, height in outline]
                            for station, outline in cross_sections], mat, bevel)


def ellipse(station, height, width, rise, count=36):
    return [(station + width * math.cos(i * math.tau / count), height + rise * math.sin(i * math.tau / count))
            for i in range(count)]


def weld_ring(part, name, outline, inner, left, right, mat, bevel=0.0):
    loops = [[(x, station, -height) for station, height in path]
             for x in (left, right) for path in (outline, inner)]
    size = len(outline)
    faces = []
    for ring, next_ring in ((0, 1), (1, 3), (3, 2), (2, 0)):
        for i in range(size):
            j = (i+1) % size
            faces.append((ring * size + i, ring * size + j, next_ring * size + j, next_ring * size + i))
    return mesh(part, name, sum(loops, []), faces, mat, bevel)


def turn(part, name, station_radii, axis_height, mat, lengthwise=True, center=(0, 0), depth_mat=None):
    rings = []
    for station, radius in station_radii:
        loop = ellipse(*center, radius, radius, 48)
        rings.append([(x, station, -axis_height - z) if lengthwise else (station, x, -z) for x, z in loop])
    obj = loft(part, name, rings, mat)
    for side in obj.data.polygons:
        side.use_smooth = len(side.vertices) == 4
    if depth_mat is not None:
        obj.data.materials.append(depth_mat)
        for face in list(obj.data.polygons)[1 + 48 * (len(rings) - 2):]:
            face.material_index = 1
    return obj


def scaled_outline(outline, factor, pivot):
    return [(pivot[0] + (u - pivot[0]) * factor, pivot[1] + (v - pivot[1]) * factor)
            for u, v in outline]


def rounded_outline(outline, amount):
    rounded = []
    for i, point in enumerate(outline):
        previous = outline[i - 1]
        following = outline[(i + 1) % len(outline)]
        for step in range(5):
            t = step / 4
            rounded.append(tuple(
                value + amount * ((1-t)**2 * (prev - value) + t**2 * (nxt - value))
                for value, prev, nxt in zip(point, previous, following)
            ))
    return rounded


def trigger_guard(outer, inner):
    outer = rounded_outline(outer, .42)
    inner = rounded_outline(inner, .42)
    band = [
        (-21, 0), (-24, .07), (-25, .17), (-25, .82), (-23, .94), (-20, 1),
        (20, 1), (23, .94), (25, .82), (25, .17), (24, .07), (21, 0),
    ]
    vertices = [(x, a + (c-a)*mix, -(b + (d-b)*mix))
                for x, mix in band for (a, b), (c, d) in zip(outer, inner)]
    size = len(outer)
    faces = []
    for i in range(len(band)):
        j = (i + 1) % len(band)
        faces.extend((i*size+k, i*size+(k+1)%size, j*size+(k+1)%size, j*size+k)
                     for k in range(size))
    obj = mesh("Frame", "Rounded trigger guard", vertices, faces, frame_metal)
    for polygon in obj.data.polygons:
        polygon.use_smooth = True


def etching(text, station, height, size, side):
    curve = bpy.data.curves.new(text, "FONT")
    curve.body = text
    curve.size = size
    curve.extrude = .04
    obj = bpy.data.objects.new(text, curve)
    bpy.context.collection.objects.link(obj)
    obj.location = (side * 49.02, station, -height)
    obj.rotation_euler = Matrix(((0, 0, side), (side, 0, 0), (0, 1, 0))).to_euler()
    obj.data.materials.append(marking)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    parts["Slide"].append(bpy.context.object)


def screw(station, height, side):
    outer = 55
    turn("Frame", "Counterbore", [(side * outer, 13.7), (side * (outer + .25), 13.1)],
         0, recess, False, (station, height))
    head = turn("Frame", "Slotted stainless screw", [(side * outer, 11.0), (side * (outer + .9), 11.0),
                (side * (outer + 1.6), 8.9)], 0, edge_metal, False, (station, height))
    outline = [(station-5.8, height-10), (station-2.6, height-10.4),
               (station+6.1, height+10), (station+2.9, height+10.4)]
    cutter = panel(None, "Screw slot cutter", outline, side*55.48, side*59, recess)
    mod = head.modifiers.new("Slotted head", "BOOLEAN")
    mod.object = cutter
    mod.material_mode = "TRANSFER"
    bpy.context.view_layer.objects.active = head
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter, do_unlink=True)


def join_part(name, pivot):
    objects = parts[name]
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        bpy.context.view_layer.objects.active = obj
        for modifier in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    result = bpy.context.object
    result.name = name
    result.data.name = name
    result.data.transform(Matrix.Scale(SCALE, 4) @ Matrix.Translation(-pivot))
    result.location = (pivot - ORIGIN) * SCALE
    return result


texture_grip()

# Frame, shaped beavertail and the full-width dust cover.
panel("Frame", "Alloy frame", [
    (31, 263), (43, 257), (67, 252), (77, 243), (86, 228), (122, 225),
    (533, 229), (592, 234), (601, 246), (597, 272), (553, 275), (473, 278),
    (443, 283), (418, 293), (403, 309), (395, 314), (389, 298), (376, 290),
    (351, 286), (252, 287), (235, 294), (225, 306), (203, 315), (98, 310),
    (92, 301), (81, 292), (70, 281), (57, 275), (37, 275), (30, 271),
], -43, 43, frame_metal, 5.0)
grip_casting = [
    (91, 241), (241, 239), (245, 248), (233, 279), (223, 308), (229, 333),
    (227, 358), (214, 389), (204, 414), (195, 451), (192, 500), (185, 540),
    (174, 545), (56, 545), (40, 538), (31, 523), (33, 496), (43, 446),
    (62, 399), (81, 364), (94, 333), (93, 315), (85, 295), (71, 280), (72, 264),
]
grip_casting = rounded_outline(grip_casting, .36)
grip_core = loft("Frame", "Alloy grip casting", [
    [(x, u, -v) for u, v in scaled_outline(grip_casting, factor, (138, 389))]
    for x, factor in [(-47, .91), (-42, .972), (-34, 1), (34, 1), (42, .972), (47, .91)]
], frame_metal)
for polygon in list(grip_core.data.polygons)[1:-1]:
    polygon.use_smooth = True

# The guard is one closed ring with a swept, oval opening.
guard_outer = [(221, 288), (246, 274), (303, 274), (356, 273), (409, 275),
               (431, 281), (421, 293), (406, 310), (398, 328), (397, 346),
               (398, 361), (386, 370), (356, 379), (317, 384), (277, 382),
               (251, 376), (230, 365), (218, 347), (213, 327), (214, 308)]
guard_inner = [(246, 299), (266, 290), (305, 289), (352, 289), (369, 293),
               (378, 302), (383, 312), (387, 323), (387, 336), (383, 348),
               (375, 357), (361, 364), (343, 370), (316, 374), (283, 371),
               (263, 366), (248, 356), (239, 342), (236, 325), (238, 310)]
trigger_guard(guard_outer, guard_inner)
for index in range(8):
    h = 329 + index * 4
    panel("Frame", "Guard checkering", [(395, h), (398, h), (399, h+1.6), (395, h+2)],
          -18, 18, dark_steel, .3)

# Twin slide rails leave a continuous open top over the barrel.
side_outline = [
    (76, 226), (83, 203), (95, 182), (113, 167), (128, 159), (304, 159),
    (306, 187), (332, 193), (588, 190), (603, 180), (617, 159), (641, 156),
    (650, 165), (650, 226), (645, 239), (90, 237), (77, 235),
]
for side in (-1, 1):
    panel("Slide", "Open-top slide rail", side_outline, side*25, side*49, silver, 4.5)
    panel("Slide", "Breech wall", [(91, 205), (118, 169), (130, 160), (301, 160),
          (303, 182), (282, 204), (254, 219), (95, 221)], side*12, side*32, silver, 3)
    panel("Slide", "Hammer recess cheek", [(79, 230), (85, 209), (96, 190),
          (118, 165), (135, 163), (140, 229)], side*14, side*35, silver, 3)
section("Slide", "Rear bridge", [(95, [(-37, 186), (-20, 177), (20, 177), (37, 186),
        (37, 228), (-37, 228)]), (128, [(-45, 164), (-31, 158), (31, 158), (45, 164),
        (45, 231), (-45, 231)]), (269, [(-44, 166), (-30, 159), (30, 159), (44, 166),
        (44, 223), (-44, 223)])], silver, 4)
turn("Slide", "Front slide bridge", [(608, 46), (620, 49), (641, 49), (649, 44),
     (650, 37), (647, 33), (607, 33)], 205, silver)
turn("Slide", "Guide end", [(598, 30), (642, 30), (648, 27), (648, 21)],
     243, barrel_metal)

# The barrel is a cosmetic exterior with a shaded recessed muzzle.
turn("Barrel", "Exposed barrel", [(260, 28), (302, 29), (316, 24), (635, 24),
     (645, 25), (666, 25), (672, 22), (672, 14), (667, 12), (657, 12)],
     187, barrel_metal, depth_mat=recess)
turn("Barrel", "Chamber shoulder", [(269, 27), (302, 27), (310, 24)], 187, silver)

# Cut the dark slot under the rear bridge and use real facets at each serration.
for side in (-1, 1):
    panel("Slide", "Extractor recess", [(204, 170), (298, 166), (303, 167), (303, 177),
          (207, 181), (200, 178), (200, 174)], side*48.7, side*49.35, recess, .5)
    panel("Slide", "Extractor", [(215, 172), (296, 169), (300, 171), (300, 174), (214, 177)],
          side*49.2, side*50.1, dark_steel, .5)
    for index in range(24):
        u = 178 + index * 5.0
        ridge = [(u, 233), (u+1.7, 233), (u+14, 198), (u+12.3, 198)]
        panel("Slide", "Slide serration", ridge, side*48.8, side*50.25, barrel_metal, .31)
    panel("Slide", "Recessed slide pin", ellipse(176, 169, 4.2, 4.2),
          side*47, side*49.9, recess, .5)

etching("BERETTA 92FS", 539, 213, 9.2, -1)
etching("9 × 19", 539, 225, 8, -1)
etching("BERETTA 92FS", 360, 213, 9.2, 1)
etching("9 × 19", 360, 225, 8, 1)

# A true front blade and two rear ears leave an open notch on the sightline.
panel("Slide", "Front sight blade", [(611, 161), (617, 147), (626, 149), (637, 154),
      (640, 161)], -8.2, 8.2, dark_steel, 1.6)
panel("Slide", "Rear sight base", [(129, 162), (134, 155), (154, 154), (162, 162),
      (161, 165)], -28, 28, dark_steel, 1.0)
for side in (-1, 1):
    panel("Slide", "Rear sight ear", [(133, 162), (139, 147), (150, 147), (156, 150),
          (161, 161)], side*13.5, side*29, dark_steel, 1.2)

hammer = [(78, 211), (74, 197), (70, 183), (70, 174), (76, 167), (83, 165),
          (91, 168), (96, 172), (96, 180), (92, 193), (91, 209), (86, 218)]
hammer_hole = [(81, 189), (78, 186), (77, 182), (77, 176), (80, 172), (84, 171),
               (88, 173), (90, 176), (89, 181), (87, 185), (85, 188), (83, 190)]
weld_ring("Hammer", "Ring hammer", hammer, hammer_hole, -11, 11, dark_steel, 1.7)
panel("Trigger", "Curved trigger", [(280, 280), (303, 280), (310, 286), (306, 297),
      (304, 312), (306, 326), (312, 338), (324, 348), (336, 357), (339, 361),
      (333, 363), (320, 358), (307, 349), (297, 337), (290, 322), (288, 309),
      (289, 299), (282, 294), (276, 287)], -9, 9, dark_steel, 3.2)

for side in (-1, 1):
    turn("Safety", "Safety pivot", [(side*45, 15), (side*50, 17), (side*55, 14)],
         0, dark_steel, False, (136, 189))
    panel("Safety", "Thumb lever", [(127, 187), (137, 180), (147, 184), (169, 186),
          (178, 193), (178, 201), (172, 205), (150, 204), (140, 208),
          (128, 204), (123, 195)], side*48, side*59, dark_steel, 3)
    turn("Slide", "Safety position dot", [(side*48.6, 4.9), (side*50, 4.5),
         (side*50.6, 3.4)], 0, safety_red, False, (139, 223))
    turn("Frame", "Takedown pivot", [(side*42, 13), (side*44.5, 12.3),
         (side*45.3, 9.5)], 0, dark_steel, False, (372, 250))
    panel("Frame", "Takedown paddle", [(374, 265), (388, 263), (399, 266),
          (404, 273), (400, 281), (377, 282), (371, 277)], side*43, side*46, dark_steel, 2.3)

panel("Frame", "Slide stop lever", [(230, 267), (248, 259), (265, 255),
      (282, 242), (297, 241), (310, 245), (319, 254), (319, 263),
      (314, 270), (268, 270), (257, 280), (233, 281)], -49, -43, dark_steel, 2.7)
for x in range(278, 313, 5):
    panel("Frame", "Slide stop ribs", [(x, 247), (x+2, 247), (x+2, 261),
          (x, 261)], -50, -48.7, recess, .35)
turn("Frame", "Magazine release", [(-49, 13), (-55, 13), (-59, 11), (-60, 9)],
     0, dark_steel, False, (218, 361))
turn("Frame", "Trigger pin", [(-44, 4.7), (-45, 4.4)], 0, dark_steel, False, (298, 278))

grip_outline = [(91, 236), (230, 236), (240, 240), (241, 249), (233, 273),
                (225, 301), (219, 326), (215, 352), (204, 380), (192, 406),
                (181, 437), (172, 471), (162, 505), (154, 531), (148, 540),
                (54, 540), (43, 536), (37, 526), (36, 509), (41, 483),
                (48, 456), (61, 423), (74, 392), (86, 363), (96, 336),
                (96, 317), (91, 302), (78, 288), (72, 276), (75, 255), (80, 244)]
for side in (-1, 1):
    pivot = (132, 382)
    tiers = [(44, 1.0), (49, 1.0), (53.5, .97), (55, .943)]
    panel_obj = loft("Frame", "Sculpted grip panel", [
        [(side * breadth, u, -v) for u, v in scaled_outline(grip_outline, scale, pivot)]
        for breadth, scale in tiers
    ], grip_edge)
    panel_obj.data.materials.append(grip)
    panel_obj.data.polygons[-1].material_index = 1
    uv = panel_obj.data.uv_layers.new()
    for loop in panel_obj.data.loops:
        vertex = panel_obj.data.vertices[loop.vertex_index].co
        uv.data[loop.index].uv = ((vertex.y - 27) / 222, (547 + vertex.z) / 311)
    screw(161, 318, side)
    screw(114, 493, side)
    badge_outer = ellipse(138, 378, 29, 30)
    badge_inner = ellipse(138, 378, 26, 27)
    turn("Frame", "Grip medallion", [(side*54.9, 27), (side*55.7, 26)],
         0, grip_edge, False, (138, 378))
    weld_ring("Frame", "Grip medallion rim", badge_outer, badge_inner, side*55.05, side*56,
              grip_edge, .6)
    for u in (-8, 0, 8):
        panel("Frame", "Medallion relief", [(136+u, 392), (137+u, 372), (134+u, 375),
              (139+u, 363), (144+u, 375), (141+u, 373), (140+u, 392)],
              side*55.5, side*56.4, dark_steel, .32)

panel("Magazine", "Magazine body", [(117, 345), (200, 345), (204, 362),
      (187, 408), (175, 466), (171, 535), (67, 539), (68, 509),
      (81, 453), (106, 393)], -33, 33, dark_steel, 6)
panel("Magazine", "Magazine footplate", [(65, 533), (184, 530), (195, 531),
      (196, 549), (192, 559), (175, 562), (71, 558), (67, 553)],
      -49, 49, grip_edge, 4.3)
for side in (-1, 1):
    for index in range(5):
        turn("Magazine", "Witness dimple", [(side*32, 3.4), (side*33.3, 3.4)],
             0, recess, False, (152-index*4, 395+index*23))

assemblies = {
    "Frame": ORIGIN, "Slide": ORIGIN, "Barrel": ORIGIN,
    "Hammer": Vector((0, 85, -201)), "Trigger": Vector((0, 296, -287)),
    "Magazine": Vector((0, 126, -549)), "Safety": Vector((0, 136, -189)),
}
objects = {name: join_part(name, pivot) for name, pivot in assemblies.items()}
objects["Safety"].parent = objects["Slide"]

for name, station, height in (("FrontSightLine", 622, 145), ("RearSightLine", 144, 145)):
    marker = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(marker)
    marker.parent = objects["Slide"]
    marker.location = (Vector((0, station, -height)) - ORIGIN) * SCALE

bpy.ops.export_scene.gltf(filepath=str(OUT / "beretta_92fs.glb"), export_format="GLB")
