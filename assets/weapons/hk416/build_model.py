"""Rebuild the Bag Job viewmodel with Blender --background --python build_model.py.

Profiles use the supplied side image as an artboard. Breadth, grip origins and
sight picture are fitted to CoolGuy. Axes at export are Godot Y-up, -Z forward.
"""
from collections import defaultdict
from math import cos, pi, sin, tau
from pathlib import Path
from tempfile import TemporaryDirectory

import bmesh
import bpy
import numpy as np
from mathutils import Vector

OUT = Path(__file__).resolve().parent
SCALE = 0.000645
bpy.ops.wm.read_factory_settings(use_empty=True)
parts = defaultdict(list)


def material(name, color, metallic, roughness):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


alloy = material("Anodized graphite", (.055, .061, .068), .72, .39)
fore = material("Bead blasted aluminum", (.072, .078, .085), .68, .53)
rail = material("Rail phosphate", (.039, .044, .050), .64, .45)
steel = material("Burnished edges", (.108, .116, .121), .81, .33)
black = material("Recesses", (.014, .017, .020), .30, .59)
poly = material("Graphite polymer", (.040, .043, .045), .08, .57)
rubber = material("Molded grip panels", (.023, .026, .027), .02, .78)
ink = material("Ceramic white ink", (.62, .63, .58), .05, .6)
red = material("Selector red", (.55, .045, .025), .05, .6)
brass = material("Magazine follower", (.30, .22, .09), .54, .45)


def grain():
    # Tileable, low-amplitude tangent-space grain on the molded pieces.
    rng = np.random.default_rng(416)
    field = rng.normal(0, 1, (128, 128))
    dx = (np.roll(field, 1, 1) - np.roll(field, -1, 1)) * .10
    dy = (np.roll(field, 1, 0) - np.roll(field, -1, 0)) * .10
    norm = np.sqrt(1 + dx*dx + dy*dy)
    pixels = np.stack((.5+.5*dx/norm, .5+.5*dy/norm, .5+.5/norm, np.ones_like(dx)), -1)
    image = bpy.data.images.new("Polymer grain", width=128, height=128)
    image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(pixels.astype(np.float32).ravel())
    with TemporaryDirectory() as folder:
        image.filepath_raw = str(Path(folder) / "polymer_grain.png")
        image.file_format = "PNG"
        image.save()
        image.pack()
    for mat, strength in [(poly, .42), (rubber, .85)]:
        nodes = mat.node_tree.nodes
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = image
        normal = nodes.new("ShaderNodeNormalMap")
        normal.inputs["Strength"].default_value = strength
        mat.node_tree.links.new(tex.outputs["Color"], normal.inputs["Color"])
        mat.node_tree.links.new(normal.outputs["Normal"], nodes["Principled BSDF"].inputs["Normal"])


def point(w, u, v):
    return Vector((w, -u, -v))


def mesh(group, name, verts, faces, mat, bevel=0):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(data)
    bm.free()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    parts[group].append(obj)
    if bevel:
        mod = obj.modifiers.new("Edge catch", "BEVEL")
        mod.width = bevel
        mod.segments = 1 if bevel < 1.7 else 2
        mod.harden_normals = True
    return obj


def loft(group, label, rings, mat, bevel=0):
    n = len(rings[0])
    faces = [tuple(reversed(range(n))), tuple(range(n*(len(rings)-1), n*len(rings)))]
    for r in range(len(rings)-1):
        for i in range(n):
            j = (i+1) % n
            faces.append((r*n+i, r*n+j, (r+1)*n+j, (r+1)*n+i))
    return mesh(group, label, sum(rings, []), faces, mat, bevel)


def panel(group, label, profile, a, b, mat, bevel=1):
    return loft(group, label, [[point(w, u, v) for u, v in profile] for w in (a, b)], mat, bevel)


def box(group, label, u, v, length, height, a, b, mat, bevel=1):
    return panel(group, label, [(u,v),(u+length,v),(u+length,v+height),(u,v+height)], a,b,mat,bevel)


def capsule(u, v, length, height):
    r = height/2
    return [(u+d+r*cos(t), v+r*sin(t)) for d, start in [(length/2-r,-pi/2),(-length/2+r,pi/2)]
            for t in (start+i*pi/8 for i in range(9))]


def end_ring(u, v, width, height, n=32, cx=0):
    return [point(cx+width*cos(i*tau/n), u, v+height*sin(i*tau/n)) for i in range(n)]


def turned(group, label, v, stations, mat, n=32):
    obj = loft(group,label,[end_ring(u,v,r,r,n) for u,r in stations],mat)
    for face in list(obj.data.polygons)[2:]:
        face.use_smooth = True
    return obj


def rect_section(u, v, w, h, c):
    return [point(x,u,v+y) for x,y in [(-w+c,-h),(w-c,-h),(w,-h+c),(w,h-c),
            (w-c,h),(-w+c,h),(-w,h-c),(-w,-h+c)]]


def apply_modifiers(obj):
    bpy.context.view_layer.objects.active = obj
    for mod in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def cut(obj, cutter):
    mod = obj.modifiers.new("Sculpted opening", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cutter
    apply_modifiers(obj)
    bpy.data.objects.remove(cutter, do_unlink=True)


def cut_group(obj):
    cutters = parts.pop("cutter")
    bpy.ops.object.select_all(action="DESELECT")
    for item in cutters:
        item.select_set(True)
    bpy.context.view_layer.objects.active = cutters[0]
    if len(cutters) > 1:
        bpy.ops.object.join()
    cut(obj, cutters[0])


def pin(group,u,v,r,side,width):
    def disk(radius,n):
        return [(u+radius*cos(i*tau/n),v+radius*sin(i*tau/n)) for i in range(n)]
    panel(group,"Fastener rim",disk(r,18),side*width,side*(width+1.8),steel,.65)
    panel(group,"Recessed head",disk(r*.70,16),side*(width+1.75),side*(width+2),rail,0)
    panel(group,"Hex socket",disk(r*.35,6),side*(width+1.97),side*(width+2.1),black,0)


grain()
# The receiver crown rolls into the side flats below its raised rail bed.
def upper_section(u, width, height):
    shoulder = [(cos(i*pi/16), -sin(i*pi/16)) for i in range(17)]
    flat = [(-1,.32),(-.89,.58),(-.78,.87),(-.58,1),(.58,1),(.78,.87),(.89,.58),(1,.32)]
    return [point(x*width,u,147+y*height) for x,y in shoulder+flat]


upper = loft("Receiver","Upper forging",[upper_section(u,w,h) for u,w,h in
     [(586,36,36),(598,42,38),(903,42,38),(936,38,36),(951,31,29)]],alloy,1.2)
for face in upper.data.polygons:
    face.use_smooth = len(face.vertices) == 4
loft("Receiver","Raised rail bed",[rect_section(u,115,w,9,3) for u,w in
     [(590,21),(603,25),(903,25),(931,19)]],alloy,1.2)
# Small forged boss on the left flat and the fence around the catch.
loft("Receiver","Forging boss",[[point(-w, 665+ru*cos(i*tau/24), 146+rv*sin(i*tau/24))
     for i in range(24)] for w,ru,rv in [(37,24,12),(42,22,11),(46,15,8),(47,8,4)]],alloy,1)
turned("Receiver","Rear collar",160,[(929,27),(938,32),(949,32),(954,27)],rail)
lower = [(599,174),(657,170),(699,179),(888,178),(937,174),(952,181),(952,225),
         (934,230),(926,245),(920,258),(845,260),(840,247),(747,247),(747,293),
         (738,306),(614,286),(611,221),(596,213)]
panel("Receiver","Lower forging",lower,-34,34,alloy,4.0)
panel("Receiver","Magazine well lip",[(610,276),(747,293),(748,304),(739,311),(610,289)],-38,38,fore,2.2)
panel("Receiver","Upper seam",[(596,177),(939,178),(938,184),(595,182)],-37.5,37.5,rail,1.1)
panel("Receiver","Brass deflector",[(821,141),(840,127),(854,131),(848,158),(835,164)],37,49,alloy,3)
panel("Receiver","Port surround",capsule(748,150,141,27),38,41,rail,1.5)
panel("Receiver","Port shadow",capsule(748,149,127,18),40,42,black,.6)
panel("Receiver","Dust cover",[(683,156),(809,156),(813,172),(807,177),(685,176)],38,44,fore,1.4)
for s in (-1,1):
    for u,v,r in [(607,200,8),(927,196,7),(815,235,4),(699,229,8)]:
        pin("Receiver",u,v,r,s,34)
    panel("Receiver","Selector paddle",[(858,221),(868,218),(889,231),(887,236),(879,236),(857,229)],s*34,s*41,rail,2)
    pin("Receiver",863,225,7,s,40)
panel("Receiver","Catch fence",[(696,224),(702,220),(748,221),(754,214),(754,195),
      (761,194),(763,229),(755,235),(703,235)],-33,-39,alloy,2.2)
panel("Receiver","Bolt catch spine",[(712,162),(737,155),(753,160),(751,177),(740,180),(737,222),(718,221)],-38,-43,rail,2)
panel("Receiver","Bolt catch pad",capsule(743,174,30,17),-41,-49,alloy,1)
for k in range(4):
    box("Receiver","Pad ribs",733,168+k*3,21,1,-49,-50,steel,.3)

# Closed visual barrel and recessed muzzle face. No mechanical internals.
turned("Barrel","Barrel exterior",160,[(63,14),(71,18),(84,17),(90,15),(111,15),(116,22),(148,22),(156,16),(590,16)],rail)
turned("Barrel","Front collar",160,[(75,18),(77,21),(82,21),(85,18),(89,18),(91,21),(99,21),(102,18)],steel)
device = turned("MuzzleDevice","Muzzle shroud",160,[(15,17),(18,21),(24,22),(62,22),(70,19),(72,15)],rail)
for k in range(6):
    # Slots only affect this decorative shroud.
    angle = k*tau/6
    ring = capsule(44,0,43,8)
    loft("cutter","Radial slot",[[point(rad*cos(angle)-t*sin(angle),u,160+rad*sin(angle)+t*cos(angle))
         for u,t in ring] for rad in (13,28)],black)
cut_group(device)
turned("MuzzleDevice","Dark front inset",160,[(14.8,12),(15.2,12)],black)

# Machined-looking octagonal sleeve and three rows of vents on the flats.
guard = loft("Handguard","Fore-end shell",[rect_section(u,162,w,h,c) for u,w,h,c in
    [(126,39,40,14),(146,52,49,16),(169,58,52,16),(582,58,52,16),(596,50,49,15)]],fore,2.0)
for u in (170,228,291,354,417,480,543):
    for v in (138,185):
        panel("cutter","Vent",capsule(u,v,28 if u==170 else 43,9),-65,65,black,0)
cut_group(guard)
turned("Handguard","Shadow behind slots",162,[(128,27),(594,29)],black)
for s in (-1,1):
    for u in (158,568):
        pin("Handguard",u,162,8,s,57)
    # A shallow side rail leaves both long rows of vents visible in profile.
    box("Handguard","Accessory rail base",193,151,351,23,s*57,s*62,rail,1.6)
    for u in range(195,541,16):
        panel("Handguard","Lateral rail lug",[(u,153),(u+3,150),(u+11,150),(u+12,172),(u+9,175),(u+1,174)],
              s*61,s*69,alloy,1.1)
box("Handguard","Lower rail base",166,211,417,5,-17,17,rail,1)
for u in range(169,578,16):
    box("Handguard","Lower lug",u,215,10,5,-22,22,alloy,1)

# Single continuous top rail rendered as one mesh with transverse teeth.
loft("TopRail","Dovetail",[rect_section(u,106,22,6,3) for u in (132,924)],rail,1)
for u in range(136,918,16):
    loft("TopRail","Rail tooth",[rect_section(p,98,w,5,2) for p,w in
         [(u,23),(u+1.3,26),(u+8,26),(u+10,23)]],alloy)

# Folding sight leaves have hinge origins. The rear aperture is actually open
# along the view axis, with the front post tip on its centerline.
def aperture(group,label,u1,u2,v,outer,inner,mat):
    n = 36
    rings = [end_ring(u,v,r,r,n) for u,r in [(u1,outer),(u2,outer),(u2,inner),(u1,inner)]]
    faces = [(k*n+i,k*n+(i+1)%n,((k+1)%4)*n+(i+1)%n,((k+1)%4)*n+i)
             for k in range(4) for i in range(n)]
    return mesh(group,label,sum(rings,[]),faces,mat,.65)


for group, u in [("FrontSight",173),("RearSight",863)]:
    length = 68 if group=="FrontSight" else 88
    panel(group,"Sight clamp",[(u-length/2,95),(u-length/2+3,77),(u+length/2-5,75),
          (u+length/2,79),(u+length/2,96)],-25,25,rail,2.4)
    for s in (-1,1):
        pin(group,u,84,8,s,25)
    panel(group,"Hinged sight base",[(u-11,80),(u-10,66),(u-6,58),(u+7,57),(u+12,76),(u+9,81)],
          -17,17,alloy,1.8)
panel("RearSight","Aperture stem",[(856,70),(856,48),(860,41),(867,41),(870,69)],-7,7,rail,1.2)
aperture("RearSight","Peep rim",858,868,36,16,11,alloy)
for s in (-1,1):
    loft("FrontSight","Protective ear",[[point(s*(x+w),173+y,v) for x,y in [(-3,-5),(3,-5),(3,5),(-3,5)]]
         for v,w in [(73,11),(53,13),(39,23),(20,26),(16,24)]],rail,1.4)
loft("FrontSight","Front post",[rect_section(173,51,2.3,15,1),rect_section(178,51,2.3,15,1)],steel,.35)

# Hollow rounded hood, sealed inner bezel and forward battery compartment.
optic = "HolographicSight"
def window_ring(u, w, h, radius):
    ring = []
    for sx, sy, angle in [(1,1,0),(-1,1,90),(-1,-1,180),(1,-1,270)]:
        for step in range(5):
            t = (angle + step*22.5)*pi/180
            ring.append(point(sx*(w-radius)+radius*cos(t), u, 21+sy*(h-radius)+radius*sin(t)))
    return ring

def hood(label, front, rear, outer, inner, material):
    rings = [window_ring(front,*outer),window_ring(rear,*outer),
             window_ring(rear,*inner),window_ring(front,*inner)]
    n = len(rings[0])
    faces = [(k*n+i,k*n+(i+1)%n,((k+1)%4)*n+(i+1)%n,((k+1)%4)*n+i)
             for k in range(4) for i in range(n)]
    mesh(optic,label,sum(rings,[]),faces,material,.85)

hood("Protective shroud",698,746,(51,39,16),(45,33,12),rail)
hood("Recessed lens seal",706,741,(45.5,33.5,12),(40,28,10),rubber)
panel(optic,"Optic pedestal",[(620,86),(621,76),(688,67),(694,52),(749,52),
      (755,61),(755,84),(746,94),(632,94)],-43,43,alloy,2.8)
loft(optic,"Battery cover",[rect_section(u,v,w,h,c) for u,v,w,h,c in
     [(605,70,30,10,7),(610,66,39,16,10),(622,62,42,19,11),(696,61,44,18,10)]],poly,2)
for u in (609,616):
    loft(optic,"Battery cap ridge",[rect_section(z,66,39,16,9) for z in (u,u+2)],rubber,.6)
for s in (-1,1):
    for u in (708,735):
        pin(optic,u,60,7,s,44)
for w in (-16,16):
    box(optic,"Rear keypad",749,62,7,13,w-10,w+10,rubber,2)
    box(optic,"Key marking",755.6,67,1,2,w-4,w+4,ink,.3)
box(optic,"Plus marking",755.6,64,1,8,15,17,ink,.3)

handle = "VerticalForegrip"
box(handle,"Rail shoe",395,210,71,20,-30,30,rail,3)
for s in (-1,1):
    pin(handle,433,221,6,s,30)
def grip_section(v, radius):
    center = 430 + (v-225)*.11
    return [point(radius*cos(i*tau/32),center+radius*1.12*sin(i*tau/32),v) for i in range(32)]
stations = [(224,32),(231,32),(240,24),(252,20),(278,21),(312,24),(345,24),(367,21),(373,18)]
foregrip = loft(handle,"Molded foregrip",[grip_section(v,r) for v,r in stations],poly,1)
for face in list(foregrip.data.polygons)[2:]:
    face.use_smooth = True
for v,r in [(315,24.8),(322,24.9),(329,24.9),(336,24.9),(343,24.9),(350,24),(357,23)]:
    loft(handle,"Grip tread",[grip_section(v+y,r+d) for y,d in [(0,-1),(1,0),(3,0),(4,-1)]],rubber)

# Separate trigger and open bow.
bow = [(738,240),(754,243),(750,263),(747,280),(752,293),(761,304),(779,313),
       (800,316),(819,312),(834,302),(843,290),(846,270),(845,250),(855,247),(855,275),
       (851,292),(841,305),(823,318),(802,325),(780,323),(760,316),(747,307),(738,292),(737,268)]
panel("Receiver","Guard bow",bow,-11,11,alloy,2.5)
panel("Trigger","Curved trigger",[(803,243),(814,245),(819,257),(817,273),(810,286),(799,302),
      (794,302),(799,292),(805,280),(809,265)],-5,5,steel,1.7)
panel("ChargingHandle","Handle shank",[(865,111),(944,109),(950,115),(950,125),(931,128),(916,119),(865,119)],-21,21,rail,2)
for s in (-1,1):
    panel("ChargingHandle","Ambidextrous latch",[(909,117),(922,108),(946,108),(950,116),(943,123),(924,126)],
          s*13,s*49,alloy,1.8)
    for k in range(4):
        box("ChargingHandle","Latch grooves",926+4*k,111,1.4,8,s*48.8,s*49.5,steel,.25)

# Molded grip and panel bordered with a narrow raised edge.
grip = [(845,244),(927,239),(931,254),(928,276),(931,297),(942,319),(954,340),(974,380),
        (985,411),(990,432),(994,444),(982,449),(894,447),(889,440),(893,431),(884,407),
        (866,349),(850,297),(844,272)]
panel("Grip","Pistol grip",grip,-38,38,poly,9)
for s in (-1,1):
    panel("Grip","Stipple insert",[(881,269),(903,267),(920,281),(922,302),(945,347),(963,391),
          (970,420),(964,426),(915,424),(902,414),(874,313),(870,285)],s*36,s*39,rubber,3)
panel("Grip","Heel cap",[(888,435),(989,434),(993,444),(983,451),(895,449)],-39,39,poly,2.2)

# Stock with a hollow sling slot and diagonal molded cheek support.
turned("Receiver","Stock tube exterior",160,[(949,23),(958,28),(966,28),(972,24),(1110,24)],alloy)
turned("Receiver","Castle collar",160,[(953,29),(957,32),(967,32),(971,29)],rail)
stock = [(1008,164),(1022,155),(1082,153),(1091,149),(1325,149),(1335,155),(1335,208),
         (1313,343),(1304,350),(1259,350),(1235,335),(1144,255),(1055,255),(1045,231),(1014,215)]
shell = panel("Stock","Adjustable stock shell",stock,-37,37,poly,5)
panel("cutter","Sling slot",capsule(1238,219,88,13),-48,48,black,0)
for s in (-1,1):
    for profile in [
        [(1152,194),(1298,194),(1301,198),(1298,204),(1165,204)],
        [(1200,239),(1298,239),(1292,274),(1240,274)],
        [(1251,284),(1291,284),(1288,310),(1281,311)]
    ]:
        panel("cutter","Molded stock relief",profile,s*33,s*45,black,0)
cut_group(shell)
cheek = loft("Stock","Rounded cheek weld",[end_ring(u,157,w,h,40) for u,w,h in
    [(1009,34,23),(1015,39,29),(1075,40,30),(1090,42,34),(1305,42,34),(1324,39,32)]],poly)
for face in list(cheek.data.polygons)[2:]:
    face.use_smooth = True
for s in (-1,1):
    panel("Stock","Sloping molded brace",[(1081,179),(1112,182),(1140,196),(1290,328),(1286,337),
          (1262,335),(1238,317),(1100,205)],s*34,s*40,rubber,2.6)
    for i in range(13):
        u,v = 1111+12*i,198+10.3*i
        panel("Stock","Brace rib",[(u-7,v-2),(u+9,v-2),(u+14,v+2),(u-3,v+2)],s*39,s*40.8,poly,.6)
    pin("Stock",1068,223,6,s,36)
    panel("Stock","Adjustment lever",[(1043,235),(1105,237),(1125,246),(1113,252),(1052,250)],s*30,s*39,rail,1.6)
pad = [(1317,123),(1337,122),(1348,130),(1349,151),(1323,342),(1313,353),(1300,351),(1310,273),(1324,160)]
panel("Stock","Recoil pad",pad,-42,42,rubber,3)
for v in range(140,341,13):
    u = 1345-(v-140)*.131
    panel("Stock","Pad tread",[(u-8,v-3),(u+2,v-2),(u+1,v+3),(u-9,v+4)],-42.5,42.5,poly,1.2)

# Curved detachable magazine with a feed-end recess and an independent follower.
mag = [(621,256),(749,273),(735,323),(724,373),(712,424),(693,514),(684,521),
       (578,494),(576,483),(594,415),(606,358),(614,302)]
body = panel("Magazine","Curved casing",mag,-24,24,poly,4)
box("cutter","Follower recess",633,248,95,43,-17,17,black,0)
cut_group(body)
panel("Magazine","Heel",[(574,472),(696,502),(697,515),(690,528),(680,530),(570,501),(567,495)],-29,29,rubber,2.5)
for s in (-1,1):
    panel("Magazine","Molded side field",[(623,301),(718,315),(700,393),(681,493),(594,471),(606,419)],
          s*23,s*25,poly,1.8)
    for i in range(3):
        u,v = 610-i*4,383+i*33
        panel("Magazine","Diagonal stiffener",[(u,v),(u+104,v-69),(u+102,v-60),(u+6,v+4)],
              s*24,s*27,alloy,1)
    for i in range(7):
        u,v = 614-2*i,318+9*i
        box("Magazine","Leading ribs",u,v,35,3,s*24,s*26,rubber,.8)
    # Small ivory witness stripe and colored corner, as on the reference.
    panel("Magazine","Witness stripe",[(653,424),(671,414),(680,415),(671,424),(663,430),(676,479),(665,475)],
          s*25,s*27.5,ink,.35)
    panel("Magazine","Color tick",[(671,414),(680,415),(686,418),(675,419)],s*25,s*27.6,red,.3)
for i in range(2):
    # Only the visible top of the loaded prop moves with the magazine.
    obj = loft("Follower","Follower ridge",[end_ring(u,271+i*4,6,5,12,-8+16*i)
               for u in (646,711)],brass)


def lettering(group, content, u, v, width, height, mat, side=-1):
    curve = bpy.data.curves.new(content, "FONT")
    curve.body = content
    curve.size = height
    curve.resolution_u = 3
    obj = bpy.data.objects.new(content, curve)
    bpy.context.collection.objects.link(obj)
    obj.location = point(side*width,u,v)
    obj.rotation_euler = (pi/2,0,side*pi/2)
    obj.data.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    parts[group].append(obj)


lettering("Receiver","HK",623,226,34.3,23,ink)
lettering("Receiver","HK 416",623,258,34.3,17,ink)
lettering("Receiver","BAG JOB   /   0416",624,269,34.3,7.4,ink)
lettering("Receiver","416",725,230,34.4,17,ink,1)
for s in (-1,1):
    for u,v,col in [(841,226,ink),(865,204,red),(899,227,red)]:
        # Printed selector pictograms on the flat receiver face.
        for du,dv,l,h in [(0,0,12,1.4),(0,5,12,1.4),(0,0,1.3,6),(11,0,1.3,6)]:
            box("Receiver","Selector marking",u+du,v+dv,l,h,s*34.15,s*34.45,col,0)


pivots = {"Magazine":(0,680,294), "Follower":(0,680,294), "FrontSight":(0,173,81),
          "RearSight":(0,863,81), "ChargingHandle":(0,932,116), "Trigger":(0,810,249),
          "Stock":(0,1010,160),"MuzzleDevice":(0,70,160),"Handguard":(0,591,162),
          "TopRail":(0,591,106),"Grip":(0,883,256),"Barrel":(0,591,160)}
finished = {}
for group, objects in parts.items():
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        apply_modifiers(obj)
        obj.select_set(True)
    obj = objects[0]
    bpy.context.view_layer.objects.active = obj
    if len(objects)>1:
        bpy.ops.object.join()
    obj.name = group
    obj.data.name = group
    uv = obj.data.uv_layers.new(name="Grain UV")
    for face in obj.data.polygons:
        axis = max(range(3),key=lambda i: abs(face.normal[i]))
        for idx in face.loop_indices:
            p = obj.data.vertices[obj.data.loops[idx].vertex_index].co
            uv.data[idx].uv = (p[(axis+1)%3]/75,p[(axis+2)%3]/75)
    pivot = point(*pivots.get(group,(0,900,323)))
    for vertex in obj.data.vertices:
        vertex.co = (vertex.co-pivot)*SCALE
    obj.location = (pivot-point(0,900,323))*SCALE
    finished[group] = obj

finished["Follower"].parent = finished["Magazine"]
finished["Follower"].location = (0,0,0)
bpy.ops.export_scene.gltf(filepath=str(OUT/"hk416.glb"), export_format="GLB",
                          export_animations=False,export_yup=True)
