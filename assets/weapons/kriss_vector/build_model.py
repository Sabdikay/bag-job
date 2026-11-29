"""Build the Vector exterior for Bag Job from its reference silhouette."""

from math import cos, sin, tau
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector

OUT = Path(__file__).resolve().parent
sys.path.insert(0, str(OUT.parent / "hk416"))
from attachment_mesh import ART_SCALE, loft, material, point

bpy.ops.wm.read_factory_settings(use_empty=True)
UNIT = .001 / ART_SCALE
polymer = material("Matte graphite polymer", (.062, .067, .072), .14, .53)
metal = material("Anodized upper", (.066, .073, .080), .65, .43)
edge = material("Blackened steel", (.092, .100, .108), .73, .35)
recess = material("Dark grooves and insets", (.022, .027, .031), .36, .62)
rubber = material("Grip rubber", (.041, .044, .048), .03, .73)
accent = material("Safety indicator", (.38, .014, .018), .19, .43)
lettering = material("Subdued receiver marks", (.15, .16, .16), .20, .65)


def p(x, y, z):
    return point(x * UNIT, y * UNIT, z * UNIT)


def bevel(obj, broadness):
    if broadness > 0:
        chamfer = obj.modifiers.new("Rolled edges", "BEVEL")
        chamfer.width = broadness * .001
        chamfer.segments = 3
        chamfer.harden_normals = True
        normals = obj.modifiers.new("Weighted face normals", "WEIGHTED_NORMAL")
        normals.keep_sharp = True
    return obj


def panel(name, shape, left, right, finish, radius=2.0):
    obj = loft(name, [[p(x, y, z) for z, y in shape] for x in (left, right)], finish)
    return bevel(obj, radius)


def rect(name, z, y, depth, height, width, finish, radius=1.0):
    return panel(name, [(z-depth/2, y-height/2), (z+depth/2, y-height/2),
                        (z+depth/2, y+height/2), (z-depth/2, y+height/2)],
                 -width/2, width/2, finish, radius)


def frame(name, outer, inner, half_width, finish, radius):
    rings = [[p(x, y, z) for z, y in profile] for x, profile in
             [(-half_width, outer), (half_width, outer), (half_width, inner), (-half_width, inner)]]
    return bevel(loft(name, rings, finish, loop=True), radius)


def turn(name, origin, axis, profile, finish, *, closed=False, sides=40):
    normal = Vector(axis).normalized()
    t = normal.cross(Vector((0, 1, 0))).normalized() if abs(normal.y) < .95 else Vector((1, 0, 0))
    b = normal.cross(t)
    rings = []
    for depth, radius in profile:
        rings.append([p(*(Vector(origin) + normal * depth +
                          (t * cos(i * tau/sides) + b * sin(i * tau/sides)) * radius))
                      for i in range(sides)])
    return loft(name, rings, finish, loop=closed, smooth=True)


def screw(side, x, y, z, radius=5):
    start = (side*x, y, z)
    turn("Fastener collar", start, (side, 0, 0),
         [(-.3, radius*1.15), (.35, radius*1.15), (.7, radius)], recess, sides=24)
    turn("Machined screw", start, (side, 0, 0),
         [(.3, radius*.88), (1.15, radius*.81), (1.35, radius*.67)], edge, sides=24)
    turn("Dark socket", start, (side, 0, 0),
         [(1.31, radius*.41), (1.41, radius*.42)], recess, sides=6)


def assembly(name, parts, pivot=None):
    if not parts:
        return
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        for modifier in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.ops.object.join()
    obj = bpy.context.object
    obj.name = name
    if pivot is not None:
        origin = p(*pivot)
        for vertex in obj.data.vertices:
            vertex.co -= origin
        obj.location += origin
    return obj


def new_parts(before):
    return [obj for obj in bpy.context.scene.objects if obj not in before]


def rail(y, start, end, width):
    rect("Rail backbone", (start+end)/2, y, end-start, 5, width*.76, metal)
    for z in range(start+4, end, 9):
        rect("Beveled rail tooth", z, y+3.4, 5.5, 4.2, width, edge, .9)


before = set(bpy.context.scene.objects)
panel("Upper receiver", [(-300,119),(-294,127),(-182,130),(60,130),(79,121),(79,101),
                         (70,91),(-49,85),(-129,81),(-240,72),(-294,56),(-307,63)],
      -20, 20, metal, 3.5)
panel("Lower action shell", [(-261,91),(-193,88),(-139,86),(-74,89),(-54,75),
                            (-55,57),(-23,-38),(-43,-52),(-137,-65),(-160,-55),
                            (-169,-22),(-180,14),(-203,41),(-246,55)],
      -25, 25, polymer, 5.2)
panel("Forward nose", [(-302,112),(-284,117),(-262,112),(-250,85),(-264,52),
                       (-295,52),(-307,63)], -22, 22, metal, 3)
rail(130, -283, 67, 24)
panel("Lower rail mounting shoe", [(-264,50),(-209,50),(-202,54),(-212,57),
                                   (-240,58),(-254,63),(-264,64),(-267,57)],
      -10.5,10.5,metal,1.25)
for z in range(-259, -209, 9):
    rect("Lower rail lug", z, 48, 5.8, 6.6, 25, edge)
for side in (-1, 1):
    panel("Underbody seam", [(-166,-20),(-155,-58),(-136,-64),(-53,-54),
                            (-40,-49),(-49,-47),(-142,-56),(-155,-50)],
          side*23, side*25.3, recess, .6)
    panel("Receiver seam", [(-288,68),(-240,75),(-168,80),(-65,86),(65,91),
                            (65,88),(-70,83),(-171,77),(-242,71),(-286,64)],
          side*19, side*20.8, recess, .8)
    for z, y, r in [(-271,83,6),(-242,94,5),(-197,106,5),(-149,107,5),
                    (-107,110,5),(-61,107,7),(-124,52,5),(-90,49,5),
                    (-53,-33,6),(-142,-36,6),(-17,108,5)]:
        screw(side, 25 if y < 70 and z > -210 else 20, y, z, r)
    for z, y, length in [(-146,-11,52),(-116,-3,63),(-67,-12,53)]:
        panel("Recessed vertical detail", [(z-5,y+length/2-6),(z,y+length/2),
              (z+5,y+length/2-4),(z+5,y-length/2+5),(z,y-length/2),
              (z-5,y-length/2+5)], side*24.3,side*25.15,recess,1.2)
    panel("Safety selector", [(-111,98),(-94,98),(-83,108),(-87,114),(-112,111)],
          side*20, side*25.6, metal, 2.0)
    panel("Red selector mark", [(-111,91),(-93,91),(-93,93),(-111,93)],
          side*20.2, side*21, accent, .35)
    panel("Vector chevron", [(-113,18),(-99,7),(-85,24),(-89,25),(-99,14),(-110,23)],
          side*24.8, side*25.25, lettering, .5)
    panel("Forward vent trim", [(-272,79),(-261,91),(-232,91),(-221,83),
                               (-230,75),(-264,73)], side*20,side*23,recess,2.7)
    for z in (-262,-251,-240):
        panel("Vent slot", [(z-3,79),(z+2,86),(z+6,86),(z+1,78)],
              side*22.9,side*23.4,edge,.45)
frame("Open trigger guard",
      [(-70,80),(-11,93),(24,81),(27,41),(36,6),(44,-20),(25,-35),(-12,-48),(-29,-38),(-43,10),(-63,59)],
      [(-52,68),(-12,76),(12,66),(17,37),(24,7),(31,-16),(19,-24),(-8,-35),(-17,-29),(-31,13),(-46,57)],
      11.5, polymer, 3.2)
assembly("Receiver", new_parts(before))

# The grip's exterior uses a baked repeating rubber pattern.
size = 192
iy, ix = np.mgrid[:size, :size]
cell_x = ((ix+3*(iy//12)) % 12 - 5.5) / 5.5
cell_y = (iy % 12 - 5.5) / 5.5
grain = np.random.default_rng(145).normal(0, .012, (size, size))
relief = np.clip(1.1 - (cell_x**2+cell_y**2), 0, 1)
rgb = .105 + .062 * relief + grain
texture = bpy.data.images.new("Rubber grain", width=size, height=size)
rgba = np.ones((size, size, 4), dtype=np.float32)
rgba[:, :, :3] = rgb[:, :, None]
texture.pixels.foreach_set(rgba.ravel())
texture.pack()
node = rubber.node_tree.nodes.new("ShaderNodeTexImage")
node.image = texture
rubber.node_tree.links.new(node.outputs["Color"], rubber.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])
grip = panel("Grip", [(-6,77),(41,81),(53,59),(67,13),(77,-11),(44,-29),
                      (34,-20),(29,8),(19,44),(19,61)], -16, 16, rubber, 6)
uv = grip.data.uv_layers.new(name="Grip repeat")
for loop in grip.data.loops:
    vertex = grip.data.vertices[loop.vertex_index].co
    uv.data[loop.index].uv = (vertex.y * 14, vertex.z * 16)
assembly("Grip", [grip])

before = set(bpy.context.scene.objects)
front_extension = 14
turn("Exposed barrel", (0,95,-291), (0,0,-1),
     [(0,11),(9,11),(12,8),(57+front_extension,8),(62+front_extension,9)], edge)
turn("Muzzle collar", (0,95,-340-front_extension), (0,0,-1),
     [(0,9.7),(6,10.5),(10,12),(29,12),(32,10),(32,6),(29,5),(21,5)],
     metal, closed=True)
for angle in (tau/8,3*tau/8,5*tau/8,7*tau/8):
    slot = [(-367,-2),(-365,-3),(-353,-3),(-350,-1.8),
            (-350,1.8),(-353,3),(-365,3),(-367,2)]
    rings = []
    for depth in (11.4, 12.15):
        rings.append([p(depth*cos(angle)-t*sin(angle), 95+depth*sin(angle)+t*cos(angle), z-front_extension)
                      for z, t in slot])
    bevel(loft("Muzzle port trim", rings, recess), .38)
assembly("Barrel", new_parts(before))

before = set(bpy.context.scene.objects)
panel("Hinge housing", [(63,126),(80,135),(108,131),(115,98),
                        (103,95),(80,78),(66,87)], -15,15,polymer,4)
frame("Stock beam with relief opening",
      [(101,132),(139,129),(176,122),(192,116),(191,103),(173,96),(122,95),(105,97)],
      [(116,120),(137,119),(161,115),(176,110),(169,105),(149,104),(126,105),(114,110)],
      14.8,polymer,2.7)
panel("Stock neck", [(178,119),(222,108),(229,100),(226,72),(200,71),
                     (198,89),(176,97),(175,105)], -15,15,polymer,4.0)
frame("Skeleton triangle", [(199,83),(226,83),(279,77),(297,68),(296,-27),(280,-41),(229,-34),(215,-17)],
      [(232,60),(245,58),(264,53),(275,47),(269,-6),(253,-23),(239,-14),(234,-4)],
      12,polymer,3.0)
panel("Rear pad", [(285,80),(298,78),(305,66),(303,-25),(299,-40),
                    (281,-46),(271,-38),(280,-26),(287,-16)],
      -16.5,16.5,recess,4)
for y in range(-28,65,10):
    rect("Pad ribs", 300, y, 6, 2.8, 31, rubber, .65)
for side in (-1,1):
    screw(side, 16,110,87,5)
    screw(side, 12,60,269,4.3)
assembly("Stock", new_parts(before), (0,112,73))

before = set(bpy.context.scene.objects)
rect("Front sight base", -247, 138, 31, 6, 21, metal)
for x in (-8.5,8.5):
    panel("Front sight wings", [(-260,138),(-256,147),(-249,150),(-242,143),(-239,138)],
          x-2.2,x+2.2,metal,1.2)
rect("Front sight blade", -252, 142, 5, 10, 2.9, edge, .6)
rect("Rear sight base", 41, 138, 29, 6.5, 22, metal)
for x in (-7.6, 7.6):
    panel("Rear aperture wings", [(34,138),(36,152),(43,154),(47,145),(47,138)],
          x-1.7,x+1.7,metal,.8)
turn("Aperture", (0,147,41), (0,0,1),
     [(-3,5.7),(3,5.7),(3,2.7),(-3,2.7)], edge,closed=True)
assembly("Sights", new_parts(before))

trigger = panel("Trigger", [(-31,75),(-19,75),(-18,69),(-24,57),(-31,54),
                           (-37,56),(-32,61),(-29,69)], -3,3,edge,1.3)
assembly("Trigger", [trigger], (0,75,-25))
bolt = panel("Bolt", [(-166,90),(-162,109),(-113,111),(-101,105),(-108,92)],
             19.3,22.6,recess,1.4)
assembly("Bolt", [bolt], (0,0,0))

before = set(bpy.context.scene.objects)
panel("Long magazine shell", [(-160,28),(-124,35),(-111,19),(-101,-53),
                              (-107,-73),(-154,-76),(-166,-65)], -11.8,11.8,metal,3.1)
panel("Magazine floorplate", [(-166,-67),(-107,-66),(-99,-72),(-101,-82),(-157,-85),(-168,-79)],
      -14,14,recess,2.0)
for side in (-1,1):
    for y in (-61,-50,-38):
        turn("Magazine witness recess", (side*11.8,y,-138), (side,0,0),
             [(-.2,2.8),(.16,2.7)], recess, sides=16)
assembly("MagazinePivot", new_parts(before), (0,-40,-131))

bpy.ops.export_scene.gltf(filepath=str(OUT/"kriss_vector.glb"), export_format="GLB", export_animations=False)
