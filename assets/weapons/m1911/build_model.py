"""Build the exterior game prop. Run blender -b -P assets/weapons/m1911/build_model.py."""
import math
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Vector

OUT = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = np.random.default_rng(1911)
parts = {}
UNIT = 0.00055


def material(name, color, metallic=0.0, roughness=0.5):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    return mat


def texture(mat, rgb):
    height, width = rgb.shape[:2]
    pixels = np.ones((height, width, 4), dtype=np.float32)
    pixels[:, :, :3] = np.clip(rgb, 0, 1)
    img = bpy.data.images.new(mat.name, width=width, height=height, alpha=False)
    img.pixels.foreach_set(pixels.ravel())
    img.pack()
    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = img
    mat.node_tree.links.new(node.outputs["Color"], mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])


steel = material("Brushed pewter", (.43, .44, .43), .78, .37)
frame = material("Parkerized frame", (.25, .27, .27), .77, .43)
edge = material("Burnished edges", (.52, .52, .48), .83, .32)
blue = material("Blued steel", (.105, .115, .12), .73, .39)
dark = material("Recess", (.022, .025, .026), .38, .58)
walnut = material("Cut walnut", (.18, .075, .037), .04, .54)
y, x = np.mgrid[:512, :512]
noise = rng.normal(0, .024, (512, 512))
brushing = rng.normal(0, .015, (512, 1))
mottle = .025 * np.sin(x / 11 + np.sin(y / 14)) * np.sin(y / 9 + x / 51)
patina = np.zeros((512,512))
for _ in range(2200):
    row, col = rng.integers(0, 512, 2)
    length = int(rng.integers(1, 14))
    patina[row, col:min(col + length,512)] += rng.uniform(-.19,.14)
texture(steel, (.57 + brushing + noise + mottle + patina)[:, :, None] * np.array([1.02, 1.01, .99]))
grain = np.sin(x * .19 + np.sin(y / 52 + x / 21) * 3)
# Tall uncut diamonds surround the grip screws, as in the reference.
diamond = np.minimum(abs(x - 181) / 74 + abs(y - 86) / 93,
                     abs(x - 310) / 74 + abs(y - 429) / 93)
cross = np.minimum(np.mod(x + y * .65, 17), np.mod(x - y * .65, 17))
relief = np.where(diamond > 1, np.where(cross < 3, -.13, np.where(cross < 6, .075, 0)), .03)
wood = .32 + noise + .034 * grain + .021 * np.sin(x / 6 + np.cos(y / 32)) + relief * .82
texture(walnut, wood[:, :, None] * np.array([1.04, .72, .53]))


def mesh_piece(part, name, verts, faces, mat, bevel=0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    parts.setdefault(part, []).append(obj)
    if bevel:
        mod = obj.modifiers.new("Rolled edges", "BEVEL")
        mod.width = bevel
        mod.segments = 1 if bevel < .8 else (2 if bevel < 1.6 else 3)
        mod.harden_normals = True
    return obj


def panel(part, name, outline, a, b, mat, bevel=1):
    n = len(outline)
    verts = [(side, px, -py) for side in (a, b) for px, py in outline]
    faces = [tuple(reversed(range(n))), tuple(range(n, 2*n))]
    faces += [(i, (i+1) % n, (i+1) % n+n, i+n) for i in range(n)]
    return mesh_piece(part, name, verts, faces, mat, bevel)


def loft(part, name, rings, mat, bevel=0):
    n = len(rings[0])
    faces = [tuple(reversed(range(n))), tuple(range(n*(len(rings)-1), n*len(rings)))]
    for r in range(len(rings)-1):
        faces.extend((r*n+i, r*n+(i+1)%n, (r+1)*n+(i+1)%n, (r+1)*n+i) for i in range(n))
    return mesh_piece(part, name, sum(rings, []), faces, mat, bevel)


def ellipse(u, v, a, b, n=24):
    return [(u+a*math.cos(i*math.tau/n), v+b*math.sin(i*math.tau/n)) for i in range(n)]


def screw(u, v, side, width, radius, part="Grip"):
    rings = [[(side*t, px, -py) for px, py in ellipse(u, v, radius*k, radius*k)]
             for t, k in [(width, 1), (width+1.4, .92), (width+1.9, .66)]]
    loft(part, "Slotted fastener", rings, edge, .4)
    panel(part, "Slot", [(u-radius*.7,v+2),(u-radius*.5,v+3.1),(u+radius*.7,v-2),(u+radius*.5,v-3.1)],
          side*(width+1.9), side*(width+2), dark, .15)


# The photo fixes the side silhouette. Change breadth in the cross sections,
# keeping the roof, floor, sight centerline and length stations in place.
SLIDE_BREADTH = 1.15
FRAME_HALF_WIDTH = 18
STOCK_OUTER_FACE = 25.5


def slide_ring(station, roof, floor, w):
    w *= SLIDE_BREADTH
    rise = min(15.0, (floor-roof)*.34)
    crown = [(math.cos(i*math.pi/20)*w*.985, roof+rise*(1-math.sin(i*math.pi/20)))
             for i in range(21)]
    mid = (roof+rise+floor)*.5
    outline = crown + [(-w,mid),(-w*.985,floor-3),(-w+3,floor),
                       (w-3,floor),(w*.985,floor-3),(w,mid)]
    return [(u,station,-v) for u,v in outline]


slide = loft("Slide", "Forged slide", [slide_ring(*ring) for ring in
    [(118,35,78,17),(125,27,79,19),(137,25,79,20),(218,25,79,20),
     (230,29,79,20),(318,29,79,20),(329,25,79,20),(518,25,78,20),(530,31,72,18)]], steel, 1.8)
# Sculpted chin of the slide below the muzzle. Its rounded underside joins
# the dust cover in the side silhouette.
loft("Slide", "Slide nose apron", [slide_ring(*ring) for ring in
    [(426,65,100,14),(438,62,103,16),(515,62,102,16),(528,61,97,14)]], steel, 2.6)
# Shallow exterior port with a contrasting curved surface visible below the lip.
port = panel("tool", "Port recess", [(272,24),(331,24),(327,44),(320,52),(281,52),(274,47)], 8, 26, dark, 2)
bpy.context.view_layer.objects.active = port
bpy.ops.object.modifier_apply(modifier=port.modifiers[0].name)
cut = slide.modifiers.new("Ejection window", "BOOLEAN")
cut.object = port
cut.operation = "DIFFERENCE"
bpy.context.view_layer.objects.active = slide
for mod in list(slide.modifiers):
    bpy.ops.object.modifier_apply(modifier=mod.name)
bpy.data.objects.remove(port, do_unlink=True)
del parts["tool"]
panel("Frame", "Port highlight", [(270,29),(327,29),(324,45),(318,49),(281,49),(273,45)], 6, 9, blue, 2)

outline = [(116,79),(435,79),(435,102),(422,106),(260,108),(242,121),(226,151),(219,165),
           (177,303),(64,292),(98,194),(113,161),(120,135),(115,119),(82,114),
           (76,106),(85,97),(104,94)]
panel("Frame", "Frame forging", outline, -FRAME_HALF_WIDTH, FRAME_HALF_WIDTH, frame, 3)
panel("Frame", "Grip safety", [(77,104),(115,102),(130,127),(126,154),(108,185),
      (99,188),(109,151),(109,129),(99,119),(82,114)], -19, 19, blue, 2)
panel("Hammer", "Hammer spur", [(67,94),(80,78),(85,63),(93,64),(108,76),(120,81),
      (125,92),(111,102),(99,88),(88,86),(75,98),(66,102),(63,99)], -8, 8, blue, 1.5)
# A continuous open bow with a swept, soft-edged section.
outer = [(223,104),(339,101),(338,119),(329,147),(318,162),(302,170),(245,171),(219,162)]
inner = [(244,115),(324,113),(323,122),(316,143),(307,154),(296,159),(254,160),(238,152)]
n = len(outer)
verts = [(w,u,-v) for w in (-9,9) for ring in (outer,inner) for u,v in ring]
faces = []
for i in range(n):
    j = (i+1)%n
    for start,end in [(0,n),(n,3*n),(3*n,2*n),(2*n,0)]:
        faces.append((start+i,start+j,end+j,end+i))
mesh_piece("Frame", "Rounded guard bow", verts, faces, frame, 2.4)
panel("Trigger", "Curved trigger face", [(241,111),(276,111),(270,118),(265,129),
      (266,140),(272,154),(264,158),(252,151),(246,141),(243,128)], -8.5, 8.5, edge, 2)
for s in (-1,1):
    grip = [(87,284),(100,234),(128,149),(151,100),(163,88),(184,86),
            (215,92),(224,101),(222,115),(170,282),(160,296),(110,290)]
    panel("Grip","Walnut stock",grip,s*FRAME_HALF_WIDTH,s*STOCK_OUTER_FACE,walnut,4.5)
    screw(182,111,s,STOCK_OUTER_FACE,7.5)
    screw(124,271,s,STOCK_OUTER_FACE,7.5)
    for j in range(15):
        px = 151+j*4.1
        panel("Slide","Rear serration",[(px,38),(px+1.8,37),(px+.9,75),(px-.7,75)],
              s*19.3*SLIDE_BREADTH,s*20.5*SLIDE_BREADTH,blue,.22)
    for u,v,r in [(125,89,3.2),(225,147,4.4),(291,90,4.7)]:
        screw(u,v,s,FRAME_HALF_WIDTH,r,"Frame")
    panel("Slide","Light-catching slide flat",[(338,40),(512,40),(511,41),(340,42)],
          s*19.5*SLIDE_BREADTH,s*19.85*SLIDE_BREADTH,edge,.15)
panel("Frame","Slide catch",[(231,83),(292,84),(296,90),(289,94),(247,91),(233,93)],-18,-21,blue,1.5)
panel("Frame","Thumb safety",[(115,99),(129,91),(157,88),(163,90),(158,95),(135,101),(122,107)],-18,-23,blue,1.3)
screw(216,149,-1,20,5.4,"Frame")
# Dark inset disks and concentric beveled lips suggest the muzzle on a closed mesh.
def face_disk(label, station, center, radius, mat):
    rings = [[(radius*k*math.cos(i*math.tau/40), station+d, -center+radius*k*math.sin(i*math.tau/40))
              for i in range(40)] for d,k in [(0,1),(1,.98),(1.5,.92)]]
    loft("Slide",label,rings,mat,.35)


face_disk("Bushing rim",529.8,46,14,blue)
face_disk("Muzzle lip",531.2,46,10.7,edge)
face_disk("Muzzle inset",532.7,46,8.2,dark)
face_disk("Recoil plug",528.6,85,8.2,frame)
for s in (-1,1):
    panel("Slide","Rear sight ear",[(147,28),(151,18),(157,15),(164,17),(168,28)],
          s*4.3,s*11.5,blue,1)
panel("Slide","Front blade",[(492,25),(497,21),(502,19),(514,20),(519,25)],-2.1,2.1,blue,.8)
panel("Magazine","Magazine body",[(94,218),(160,226),(177,295),(169,302),(72,291)],
      -12,12,blue,2)
panel("Magazine","Baseplate",[(67,286),(177,300),(183,302),(182,308),(65,294)],
      -18,18,blue,1.8)
# The lanyard ring reads in silhouette below the heel.
ring = []
for i in range(25):
    angle = math.tau*i/24
    ring.append([(2.1*math.sin(j*math.tau/8), 132+(9+2.1*math.cos(j*math.tau/8))*math.cos(angle),
                  -301+(12+2.1*math.cos(j*math.tau/8))*math.sin(angle)) for j in range(8)])
loft("Frame", "Lanyard ring", ring, blue)
for j in range(7):
    panel("Hammer","Spur knurl",[(75+j*1.9,82-j*1.9),(77+j*1.9,82-j*1.9),
          (79+j*1.9,84-j*1.9),(77+j*1.9,84-j*1.9)],-8.3,8.3,frame,.3)

# Collapse static details to six moving parts, preserving material slots.
pivots = {"Hammer":(0,115,-92), "Trigger":(0,243,-118), "Magazine":(0,122,-289)}
for part, objects in parts.items():
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        bpy.context.view_layer.objects.active = obj
        for mod in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    obj = objects[0]
    obj.name = part
    uv = obj.data.uv_layers.new(name="Surface")
    for loop in obj.data.loops:
        w, u, h = obj.data.vertices[loop.vertex_index].co
        uv.data[loop.index].uv = ((u-80)/148 if part=="Grip" else u/470+w/600,
                                  (h+296)/211 if part=="Grip" else h/120+w/130)
    pivot = Vector(pivots.get(part,(0,150,-185)))
    for vertex in obj.data.vertices:
        vertex.co = (vertex.co-pivot)*UNIT
    obj.location = (pivot-Vector((0,150,-185)))*UNIT + Vector((0,-.032,0))
    normals = obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    normals.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier=normals.name)
bpy.ops.export_scene.gltf(filepath=str(OUT/"m1911.glb"), export_format="GLB", export_yup=True,
                          export_animations=False, export_cameras=False, export_lights=False)
