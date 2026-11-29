"""Build the Bag Job MP5 exterior from the supplied side-view silhouette."""

from math import cos, sin, tau
from pathlib import Path
import sys

import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parent
sys.path.insert(0, str(OUT.parent / "hk416"))
from attachment_mesh import ART_SCALE, loft, material, point

bpy.ops.wm.read_factory_settings(use_empty=True)

# Trace landmarks in side-view image space. Transverse depth is authored separately.
UNIT = .00064
ORIGIN = (780, 348)
fde = material("FDE coated receiver", (.326, .223, .100), .40, .47)
fde_edge = material("FDE stamped edges", (.383, .270, .127), .35, .42)
polymer = material("FDE molded polymer", (.302, .215, .103), .03, .66)
polymer_inset = material("FDE grip texture", (.261, .183, .085), .02, .71)
olive = material("Olive gray handguard", (.212, .215, .162), .36, .57)
rail_metal = material("Dark gray anodized rails", (.117, .124, .104), .60, .47)
steel = material("Blackened steel", (.063, .069, .073), .79, .34)
edge = material("Satin steel edges", (.133, .143, .143), .71, .33)
recess = material("Recessed black finish", (.024, .029, .031), .30, .58)
rubber = material("Textured black pad", (.038, .040, .038), .02, .76)
red = material("Muted red selector marks", (.42, .074, .038), .15, .49)
ivory = material("Ivory selector indicator", (.63, .59, .45), .12, .54)


def p(across, along, down):
    scale = UNIT / ART_SCALE
    return point(across * scale, (ORIGIN[1] - down) * scale, (along - ORIGIN[0]) * scale)


def bevel(obj, radius):
    if radius <= 0:
        return obj
    chamfer = obj.modifiers.new("Edge bevel", "BEVEL")
    chamfer.width = radius * UNIT
    chamfer.segments = 3 if radius >= 2.5 else 2
    chamfer.harden_normals = True
    normals = obj.modifiers.new("Weighted face normals", "WEIGHTED_NORMAL")
    normals.keep_sharp = True
    return obj


def panel(name, contour, left, right, finish, radius=1.5):
    rings = [[p(across, along, down) for along, down in contour] for across in sorted((left, right))]
    return bevel(loft(name, rings, finish), radius)


def frame(name, outer, inner, left, right, finish, radius=1.5):
    left, right = sorted((left, right))
    rings = [[p(across, along, down) for along, down in contour]
             for across, contour in [(left, outer), (right, outer), (right, inner), (left, inner)]]
    return bevel(loft(name, rings, finish, loop=True), radius)


def tile(name, along, down, length, height, left, right, finish, radius=1):
    contour = [(along - length / 2, down - height / 2), (along + length / 2, down - height / 2),
               (along + length / 2, down + height / 2), (along - length / 2, down + height / 2)]
    return panel(name, contour, left, right, finish, radius)


def turn(name, origin, axis, profile, finish, *, closed=False, sides=24):
    axis = Vector(axis).normalized()
    tangent = axis.cross(Vector((0, 0, 1))).normalized() if abs(axis.z) < .95 else Vector((1, 0, 0))
    bitangent = axis.cross(tangent)
    origin = Vector(origin)
    rings = [[p(*(origin + axis * offset + (tangent * cos(i * tau / sides)
              + bitangent * sin(i * tau / sides)) * radius)) for i in range(sides)]
             for offset, radius in profile]
    return loft(name, rings, finish, loop=closed, smooth=True)


def apply_modifiers(obj):
    bpy.context.view_layer.objects.active = obj
    for modifier in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=modifier.name)


def join(name, previous, pivot=None):
    bpy.ops.object.select_all(action="DESELECT")
    objects = [obj for obj in bpy.context.scene.objects if obj not in previous]
    for obj in objects:
        obj.select_set(True)
        apply_modifiers(obj)
    if len(objects) > 1:
        bpy.ops.object.join()
    obj = bpy.context.object
    obj.name = name
    if pivot is not None:
        offset = p(*pivot)
        for vertex in obj.data.vertices:
            vertex.co -= offset
        obj.location = offset
    return set(bpy.context.scene.objects)


def cut(owner, tool):
    bpy.context.view_layer.objects.active = owner
    modifier = owner.modifiers.new("Recess", "BOOLEAN")
    modifier.object = tool
    owner.modifiers.move(len(owner.modifiers) - 1, 0)
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.data.objects.remove(tool, do_unlink=True)


def stud(side, across, along, down, radius, finish=edge):
    origin = (side * across, along, down)
    turn("Fastener seat", origin, (side, 0, 0),
         [(-1, radius * 1.14), (.6, radius * 1.14), (1.2, radius)], recess, sides=16)
    turn("Fastener head", origin, (side, 0, 0),
         [(.8, radius * .82), (2.0, radius * .84), (2.6, radius * .68)], finish, sides=16)
    turn("Socket", origin, (side, 0, 0),
         [(2.51, radius * .38), (2.65, radius * .38)], recess, sides=6)


def receiver_shell():
    # The inward fold on each side carries the dark stock track under the rounded upper.
    section = [(0, 138), (16, 140), (28, 146), (35, 156), (39, 171), (39, 200),
               (36, 210), (30, 216), (30, 237), (35, 247), (30, 257), (20, 260),
               (-20, 260), (-30, 257), (-35, 247), (-30, 237), (-30, 216), (-36, 210),
               (-39, 200), (-39, 171), (-35, 156), (-28, 146), (-16, 140)]
    stations = [(433, .83, 3), (445, 1, 0), (883, 1, 0), (893, .96, 2), (898, .86, 4)]
    return loft("Rolled receiver shell", [[p(x * width, along, down + shift) for x, down in section]
                for along, width, shift in stations], fde, smooth=True)


parts = set()
receiver_shell()
panel("Molded trigger housing", [(521, 261), (554, 249), (883, 248), (899, 257),
      (896, 287), (888, 299), (871, 300), (854, 308), (841, 325), (842, 343),
      (833, 351), (606, 351), (579, 343), (550, 325), (520, 323)], -32, 32, polymer, 5)
panel("Magazine well collar", [(512, 248), (603, 251), (598, 283), (585, 310),
      (582, 326), (568, 336), (516, 318), (508, 304), (515, 281)], -30, 30, fde, 4)
panel("Front receiver band", [(436, 146), (450, 146), (464, 157), (465, 242),
      (454, 262), (440, 259), (435, 246)], -39, 39, fde_edge, 3)
panel("Rear sliding-stock cap", [(880, 142), (947, 137), (957, 141), (974, 171),
      (985, 198), (988, 232), (976, 254), (954, 258), (946, 286), (894, 293),
      (887, 286), (890, 250), (882, 229)], -42, 42, fde, 5)
panel("Rear cap reinforcing rib", [(906, 141), (915, 139), (925, 146), (928, 169),
      (930, 239), (924, 256), (911, 257), (915, 238), (914, 167)], -44, 44, fde_edge, 3)
guard_outer = [(607, 339), (647, 339), (755, 339), (771, 351), (783, 388),
               (774, 406), (750, 417), (720, 423), (675, 422), (654, 415), (642, 401), (629, 364)]
guard_inner = [(635, 348), (654, 348), (745, 347), (755, 357), (765, 386),
               (764, 395), (745, 406), (719, 410), (681, 410), (664, 406), (655, 393), (649, 363)]
frame("Open trigger guard", guard_outer, guard_inner, -13, 13, polymer, 2.8)
for side in (-1, 1):
    panel("Inset stock guide", [(558, 217), (575, 212), (884, 212), (895, 220),
          (889, 243), (866, 246), (585, 246), (571, 241)], side * 29, side * 36, steel, 3)
    panel("Burnished guide edge", [(566, 218), (883, 216), (889, 219), (887, 224),
          (566, 225)], side * 35, side * 37.1, edge, 1.1)
    panel("Lower housing seam", [(643, 249), (649, 249), (647, 339), (643, 346)], side * 31, side * 32.2, fde, .6)
    panel("Magazine release fence", [(516, 284), (548, 282), (559, 286), (561, 308),
          (551, 325), (522, 324), (511, 311)], side * 29, side * 38, fde_edge, 2)
    panel("Magazine release button", [(567, 287), (602, 282), (615, 285), (620, 299),
          (614, 312), (573, 316), (567, 309)], side * 30, side * 38, steel, 2.5)
    stud(side, 38, 534, 303, 8, fde)
    stud(side, 32, 605, 331, 7)
    stud(side, 42, 917, 271, 10)
    stud(side, 39, 459, 243, 4.2, fde)
panel("Ejection port recess", [(597, 161), (687, 158), (705, 166), (703, 186),
      (690, 194), (602, 192), (594, 184)], 37.9, 40, recess, 2)
parts = join("Receiver", parts)

panel("Ejection port insert", [(601, 165), (673, 163), (681, 169), (681, 184),
      (674, 188), (604, 186), (600, 181)], 39, 41.8, steel, 1.8)
tile("Extractor edge", 667, 167, 20, 2.6, 41.4, 42.0, edge, .4)
parts = join("Bolt", parts, (0, 642, 175))

grip = [(758, 336), (795, 330), (826, 333), (843, 344), (853, 368), (874, 402),
        (897, 439), (921, 470), (925, 479), (911, 493), (854, 526), (836, 532),
        (823, 528), (821, 518), (808, 479), (793, 438), (778, 415), (766, 407),
        (772, 387), (763, 364)]
panel("Rounded pistol grip", grip, -29, 29, polymer, 8)
for side in (-1, 1):
    panel("Molded grip palm panel", [(777, 377), (798, 360), (832, 351), (839, 369),
          (893, 458), (906, 478), (851, 510), (834, 509), (815, 458), (793, 414)],
          side * 27, side * 29.8, polymer_inset, 3)
    for i in range(8):
        down, along = 402 + i * 10, 797 + i * 4.7
        panel("Grip checkering ridge", [(along, down), (along + 53, down - 23),
              (along + 54, down - 20), (along + 1, down + 3)], side * 29.3, side * 30.2, polymer, .35)
parts = join("Grip", parts)

panel("Curved trigger", [(703, 342), (729, 343), (733, 360), (731, 379), (723, 396),
      (708, 407), (700, 405), (708, 391), (715, 375), (716, 365), (710, 354)], -6, 6, steel, 2.4)
parts = join("Trigger", parts, (0, 719, 347))

shell = panel("Handguard shell", [(132, 186), (167, 179), (436, 180), (447, 191), (449, 242),
             (440, 257), (139, 258), (131, 245)], -46, 46, olive, 6)
apply_modifiers(shell)
tile("Handguard upper seam", 291, 192, 273, 8, -44, 44, rail_metal, 2)
tile("Lower handguard seam", 290, 250, 292, 6, -44, 44, rail_metal, 1.6)
tile("Lower rail base", 329, 261, 208, 11, -17, 17, rail_metal, 2)
for along in range(236, 429, 17):
    section = [(-14, 261), (14, 261), (17, 265), (17, 271), (13, 276),
               (-13, 276), (-17, 271), (-17, 265)]
    bevel(loft("Lower Picatinny lug", [[p(x, z, y) for x, y in section]
                for z in (along - 5.5, along + 5.5)], rail_metal), 1)
for side in (-1, 1):
    tile("Side rail mounting shoe", 280, 223, 123, 49, side * 44, side * 49, rail_metal, 2.8)
    for along in range(227, 331, 12):
        section = [(48, 202), (54, 202), (59, 207), (59, 238), (54, 244), (48, 244)]
        bevel(loft("Side Picatinny lug", [[p(side * x, z, y) for x, y in section]
                    for z in (along - 3.6, along + 3.6)], rail_metal), .9)
    for along in (357, 401):
        keyhole = [(along - 12, 222), (along - 9, 216), (along - 5, 214), (along, 215),
                   (along + 4, 219), (along + 13, 219), (along + 16, 222),
                   (along + 13, 226), (along + 4, 226), (along, 230), (along - 7, 231),
                   (along - 11, 227)]
        tool = panel("Vent cutter", keyhole, side * 38, side * 48, recess, 0)
        cut(shell, tool)
        panel("Dark vent floor", keyhole, side * 38, side * 38.5, recess, 0)
    stud(side, 46, 159, 216, 4.5, rail_metal)
    stud(side, 59, 238, 222, 6)
    stud(side, 59, 325, 222, 6)
parts = join("Handguard", parts)

turn("Cocking tube liner", (0, 135, 161), (0, 1, 0),
     [(0, 17), (15, 20), (286, 20), (314, 17)], steel)
section = [(cos(i * tau / 36) * 35, 161 + sin(i * tau / 36) * 23) for i in range(36)]
# The dark charging track lies in an open seam along the left wall of the tube.
section = section[21:] + section[:16] + [(-28, 167), (-27, 157)]
loft("Profiled cocking tube", [[p(x * scale, along, down) for x, down in section]
     for along, scale in [(147, .83), (162, 1), (444, 1), (463, .87)]], fde, smooth=True)
panel("Inset charging track", [(245, 155), (420, 155), (432, 157), (434, 163),
      (430, 168), (245, 168)], -28, -26, steel, 1.3)
turn("Cocking tube collar", (0, 132, 161), (0, 1, 0),
     [(0, 22), (5, 25), (15, 25), (19, 22)], fde_edge)
panel("Forward track termination", [(169, 147), (248, 144), (276, 150), (280, 169),
      (266, 176), (165, 180)], -35, -27, fde, 2.6)
panel("Rear track termination", [(402, 143), (446, 141), (447, 181), (426, 183),
      (431, 171), (436, 166), (435, 154), (429, 149), (402, 150)], -36, -27, fde, 2)
panel("Optic rail saddle", [(497, 131), (778, 131), (791, 140), (787, 172), (780, 181),
      (507, 181), (491, 175), (490, 140)], -36, 36, olive, 4)
tile("Upper rail base", 641, 133, 294, 14, -17, 17, rail_metal, 2)
for along in range(499, 788, 16):
    section = [(-15, 127), (-18, 123), (-18, 119), (-13, 116), (13, 116),
               (18, 119), (18, 123), (15, 127)]
    bevel(loft("Upper Picatinny lug", [[p(x, z, y) for x, y in section]
                for z in (along - 4.5, along + 4.5)], edge), .7)
parts = join("UpperAssembly", parts)

turn("Charging handle shaft", (-27, 287, 155), (-1, 0, 0),
     [(0, 6), (12, 7), (24, 6)], steel, sides=24)
turn("Rounded charging handle", (-45, 287, 155), (-1, 0, 0),
     [(0, 15), (4, 20), (12, 21), (19, 19), (23, 14)], fde_edge)
for i in range(6):
    tile("Charging handle traction", 279 + i * 3, 169 + abs(i - 2.5), 1.2, 5, -66, -62, fde, .35)
parts = join("ChargingHandle", parts, (-27, 287, 155))

turn("Front assembly collar", (0, 92, 217), (0, 1, 0),
     [(0, 16), (8, 23), (37, 23), (44, 19), (65, 17)], fde, sides=40)
turn("Dark muzzle sleeve", (0, 25, 217), (0, 1, 0),
     [(0, 13), (5, 16), (49, 16), (55, 14), (67, 14),
      (67, 8), (14, 8), (1, 9), (0, 10)], steel, closed=True, sides=40)
turn("Muzzle shoulder", (0, 86, 217), (0, 1, 0),
     [(-15, 16), (-10, 17), (-5, 20), (2, 20), (8, 16)], edge)
for i in range(3):
    angle = i * tau / 3
    center = (cos(angle) * 15, 81, 217 + sin(angle) * 15)
    turn("Muzzle sleeve facet", center, (0, 1, 0), [(0, 5), (7, 5), (11, 3)], steel, sides=8)
turn("Recessed muzzle face", (0, 43, 217), (0, 1, 0), [(0, 8), (2, 8)], recess)
parts = join("MuzzleAssembly", parts)

sight_line = 108
panel("Front sight tower", [(100, 133), (124, 127), (142, 137), (140, 167),
      (137, 190), (125, 211), (105, 211), (96, 192), (97, 154)], -24, 24, fde, 4)
turn("Circular front sight hood", (0, 103, sight_line), (0, 1, 0),
     [(0, 27), (2, 31), (28, 31), (32, 28), (32, 23), (28, 22),
      (4, 22), (0, 23)], fde_edge, closed=True, sides=48)
bevel(loft("Front sight blade", [[p(x, along, down) for x, down in section]
           for along, section in [(113, [(-8, 137), (-2, sight_line), (2, sight_line), (8, 137)]),
                                  (128, [(-8, 137), (-2, sight_line), (2, sight_line), (8, 137)])]], steel), .65)
parts = join("FrontSight", parts)

panel("Rear sight saddle", [(792, 144), (797, 132), (811, 128), (855, 128),
      (871, 135), (875, 146), (862, 153), (797, 153)], -27, 27, fde_edge, 3)
turn("Drum foot", (0, 830, 139), (0, 0, -1),
     [(0, 24), (4, 28), (12, 26)], steel, sides=32)
drum = loft("Diopter drum", [[p(cos(i*tau/40) * radius, along + sin(i*tau/40) * radius,
             down + sin(i*tau/40) * tilt) for i in range(40)]
            for down, along, radius, tilt in [(131, 835, 25, 0), (126, 836, 32, 2),
                                              (102, 825, 31, 7), (95, 822, 25, 7)]], steel, smooth=True)
aperture = turn("Rear peep cutter", (0, 783, sight_line), (0, 1, 0),
                [(0, 8), (23, 8), (31, 6), (60, 6), (74, 8), (97, 8)], recess)
cut(drum, aperture)
bevel(drum, 1.3)
for angle in (-.6, 0, .6, 2.5, 3.1, 3.7):
    x, z = cos(angle) * 28, 830 + sin(angle) * 28
    turn("Drum fluting", (x, z, 127), (0, 0, -1), [(0, 2.3), (10, 2.3), (13, 1.1)], edge, sides=8)
stud(1, 29, 827, 113, 3, edge)
parts = join("RearSight", parts, (0, 830, sight_line))

for side in (-1, 1):
    turn("Telescoping stock strut", (side * 26, 939, 231), (0, 1, 0),
         [(0, 7), (7, 8), (100, 8), (110, 7)], steel, sides=16)
panel("Stock heel shell", [(986, 184), (1000, 174), (1117, 164), (1133, 173),
      (1143, 196), (1145, 239), (1150, 289), (1158, 343), (1153, 380),
      (1141, 396), (1125, 402), (1113, 394), (1107, 372), (1100, 352),
      (1090, 306), (1080, 280), (1068, 262), (1052, 254), (996, 254),
      (987, 246), (993, 226), (987, 204)], -32, 32, polymer, 7)
panel("Molded stock cheek ridge", [(1001, 179), (1115, 169), (1128, 179), (1131, 203),
      (1111, 210), (1005, 213), (994, 204)], -32, 32, fde_edge, 4)
panel("Swept rubber buttpad", [(1127, 177), (1146, 173), (1155, 179), (1156, 196),
      (1154, 243), (1157, 292), (1161, 328), (1170, 366), (1168, 378),
      (1147, 391), (1139, 386), (1143, 365), (1137, 324), (1132, 276),
      (1130, 235), (1132, 199)], -33, 33, rubber, 5)
for i in range(16):
    down = 195 + 11 * i
    along = min(1170, 1156 + max(0, down - 277) * .14)
    tile("Buttpad tread", along - 1, down, 3.5, 3, -25, 25, recess, .85)
outer = [(1088, 340), (1100, 330), (1114, 337), (1119, 354), (1111, 373), (1093, 374), (1081, 365), (1078, 352)]
inner = [(1092, 346), (1100, 342), (1107, 345), (1109, 354), (1105, 361), (1096, 363), (1090, 359), (1088, 352)]
frame("Stock sling loop", outer, inner, -12, 12, fde, 2)
parts = join("Stock", parts, (0, 940, 232))

selector_pivot = (0, 757, 298)
for side in (-1, 1):
    turn("Selector spindle", (side * 31, 757, 298), (side, 0, 0),
         [(0, 15), (5, 15), (7, 12)], fde)
    panel("Selector lever", [(744, 305), (745, 288), (765, 273), (779, 263),
          (786, 267), (790, 278), (775, 310), (763, 317), (752, 316)], side * 35, side * 44, fde_edge, 3.2)
    panel("Painted selector index", [(747, 309), (750, 309), (755, 301), (753, 300)],
          side * 43, side * 44.5, ivory, .35)
parts = join("Selector", parts, selector_pivot)

for side in (-1, 1):
    for along, down, count, ink in [(739, 269, 6, red), (686, 293, 3, red),
                                    (713, 318, 1, red), (743, 336, 1, ivory)]:
        width = 6.2 + count * 14
        outer = [(along - width/2, down - 5), (along + width/2, down - 5),
                 (along + width/2, down + 5), (along - width/2, down + 5)]
        inner = [(along - width/2 + 1.5, down - 3.6), (along + width/2 - 1.5, down - 3.6),
                 (along + width/2 - 1.5, down + 3.6), (along - width/2 + 1.5, down + 3.6)]
        frame("Selector marking border", outer, inner, side * 31.9, side * 32.3, ink, 0)
        for i in range(count):
            center = along + (i - (count - 1) / 2) * 14
            panel("Selector pictogram", [(center - 5, down - 1.3), (center + 1, down - 1.3),
                  (center + 5, down), (center + 1, down + 1.3), (center - 5, down + 1.3)],
                  side * 31.9, side * 32.35, ink, 0)
parts = join("ReceiverMarkings", parts)


def magazine_section(along, down, breadth, depth, tilt):
    section = [(-breadth, -depth + 4), (-breadth + 4, -depth), (breadth - 4, -depth),
               (breadth, -depth + 4), (breadth, depth - 4), (breadth - 4, depth),
               (-breadth + 4, depth), (-breadth, depth - 4)]
    return [p(x, along + shift * cos(tilt), down + shift * sin(tilt)) for x, shift in section]


def magazine_path(t):
    return 550 - 60*t - 58*t*t, 310 + 303*t


stations = sorted([n / 24 for n in range(25)] + [.012, .985])
rings = []
for t in stations:
    along, down = magazine_path(t)
    tilt = .19 + t * .4
    rings.append(magazine_section(along, down, 22 - 2*t, 34 - 3*t, tilt))
loft("Curved steel magazine body", rings, fde, smooth=True)
for side in (-1, 1):
    for distance, width, finish in [(-24, 4, fde_edge), (-18, 2, polymer_inset), (25, 3, fde_edge)]:
        band = []
        for n in range(23):
            t = .06 + .90 * n / 22
            along, down = magazine_path(t)
            tilt = .19 + t * .4
            half_width = width * min(1, (n + 1) / 2, (23 - n) / 2)
            band.append([p(side * (21.5 - 2*t + relief),
                           along + (distance + offset) * cos(tilt), down + (distance + offset) * sin(tilt))
                         for offset, relief in [(-half_width, 0), (-half_width * .63, 1.9),
                                                (half_width * .63, 1.9), (half_width, 0)]])
        loft("Stamped magazine rib", band, finish, smooth=True)
for name, finish, start, end in [("Feed-end seam", steel, -.018, .010), ("Beveled floorplate", steel, .985, 1.018)]:
    rings = []
    for t in (start, start + .007, end - .007, end):
        along, down = magazine_path(t)
        rim = 0 if t in (start, end) else 1.8
        rings.append(magazine_section(along, down, 22 - 2*t + rim, 34 - 3*t + rim, .19 + .4*t))
    loft(name, rings, finish, smooth=True)
join("MagazinePivot", parts, (0, 550, 310))

bpy.ops.export_scene.gltf(filepath=str(OUT / "mp5.glb"), export_format="GLB", export_animations=False)
