"""Build the exterior Desert Eagle game mesh. Run from Blender in background mode."""

from math import cos, pi, sin, tau
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector


OUT = Path(__file__).resolve().parent
SCALE = .00025
ORIGIN = Vector((0, -728, -684))
bpy.ops.wm.read_factory_settings(use_empty=True)
parts = {}


def material(name, color, metallic, roughness):
    result = bpy.data.materials.new(name)
    if result.node_tree is None:
        result.use_nodes = True
    bsdf = result.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return result


slide_metal = material("Brushed stainless", (.53, .57, .62), .93, .28)
barrel_metal = material("Polished stainless barrel", (.63, .66, .69), .96, .24)
frame_metal = material("Satin silver frame", (.51, .54, .58), .86, .34)
bevel_metal = material("Bright machined edges", (.70, .72, .74), .92, .25)
control = material("Blackened controls", (.034, .039, .047), .79, .32)
rail = material("Matte steel rail", (.063, .069, .079), .85, .34)
recess = material("Shadowed relief", (.011, .013, .017), .30, .5)
rubber = material("Moulded rubber", (.017, .020, .024), .03, .63)
grip = material("Stippled rubber", (.024, .027, .030), .03, .70)
red = material("Red enamel", (.55, .012, .018), .11, .31)
engraving = material("Engraving", (.24, .26, .285), .85, .38)


def point(side, station, height):
    return side, -station, -height


def loop(station, height, width, rise, size=32):
    return [(station + width*cos(i*tau/size), height + rise*sin(i*tau/size)) for i in range(size)]


def make_mesh(part, name, vertices, faces, mat, bevel=0):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    editable = bmesh.new()
    editable.from_mesh(data)
    bmesh.ops.recalc_face_normals(editable, faces=list(editable.faces))
    editable.to_mesh(data)
    editable.free()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    if mat in (slide_metal, barrel_metal, frame_metal):
        projected = data.uv_layers.new()
        for item in data.loops:
            vertex = data.vertices[item.vertex_index].co
            projected.data[item.index].uv = (-vertex.y / 1040, (-vertex.z + vertex.x * .28) / 800)
    if part is not None:
        parts.setdefault(part, []).append(obj)
    if bevel:
        modifier = obj.modifiers.new("Edge bevel", "BEVEL")
        modifier.width = bevel
        modifier.segments = 3 if bevel >= 2 else 2
        modifier.harden_normals = True
    return obj


def loft(part, name, rings, mat, bevel=0, smooth=False):
    size = len(rings[0])
    faces = [tuple(reversed(range(size)))]
    for index in range(len(rings)-1):
        a = index * size
        b = a + size
        faces.extend((a+i, a+(i+1)%size, b+(i+1)%size, b+i) for i in range(size))
    faces.append(tuple(range((len(rings)-1)*size, len(rings)*size)))
    obj = make_mesh(part, name, sum(rings, []), faces, mat, bevel)
    if smooth:
        for polygon in list(obj.data.polygons)[1:-1]:
            polygon.use_smooth = True
    return obj


def panel(part, name, outline, left, right, mat, bevel=0):
    return loft(part, name, [[point(x, u, h) for u, h in outline]
                            for x in (left, right)], mat, bevel)


def section(part, name, profiles, mat, bevel=0):
    return loft(part, name, [[point(x, u, h) for x, h in outline]
                             for u, outline in profiles], mat, bevel)


def round_corners(outline, size=.32):
    result = []
    for i, p in enumerate(outline):
        previous, following = outline[i-1], outline[(i+1)%len(outline)]
        for step in range(4):
            t = step/3
            result.append(tuple(v + size*((1-t)**2*(a-v) + t*t*(b-v)) for v,a,b in zip(p,previous,following)))
    return result


def guard_ring(outer, inner):
    outer, inner = round_corners(outer), round_corners(inner)
    band = [(-28,0),(-34,.14),(-34,.84),(-29,1),(29,1),(34,.84),(34,.14),(28,0)]
    size = len(outer)
    verts = [point(x, u + (v-u)*a, h + (g-h)*a)
             for x,a in band for (u,h),(v,g) in zip(outer,inner)]
    faces = []
    for ring in range(len(band)):
        next_ring = (ring+1)%len(band)
        faces.extend((ring*size+i, ring*size+(i+1)%size, next_ring*size+(i+1)%size, next_ring*size+i)
                     for i in range(size))
    obj=make_mesh("Frame","Rounded square trigger guard",verts,faces,frame_metal)
    for face in obj.data.polygons:
        face.use_smooth=True


def side_pin(part, name, u, h, sizes, mat):
    return loft(part, name, [[point(x, a, b) for a,b in loop(u,h,r,r,36)]
                             for x,r in sizes], mat, smooth=True)


def barrel_turn(name, stations, h, mat, inner_material=None):
    mesh = loft("Barrel", name, [[point(x, u, y) for x,y in loop(0,h,r,r,56)]
                                 for u,r in stations], mat, smooth=True)
    if inner_material:
        mesh.data.materials.append(inner_material)
        for face in list(mesh.data.polygons)[1+(len(stations)-2)*56:]:
            face.material_index=1
    return mesh


def engraving_text(text, station, height, width, side, power=1.0):
    curve = bpy.data.curves.new(text, "FONT")
    curve.body = text
    curve.size = width
    curve.extrude = .025
    obj = bpy.data.objects.new(text, curve)
    bpy.context.collection.objects.link(obj)
    obj.location = point(side*power, station, height)
    obj.rotation_euler = Matrix(((0,0,side),(side,0,0),(0,1,0))).to_euler()
    obj.data.materials.append(engraving)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active=obj
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    parts["Slide"].append(bpy.context.object)


def texture(mat, name, rgb, normal=False):
    height, width = rgb.shape[:2]
    img=bpy.data.images.new(name,width=width,height=height,alpha=False)
    if normal:
        img.colorspace_settings.name="Non-Color"
    pixels=np.ones((height,width,4),dtype=np.float32)
    pixels[:,:,:3]=np.clip(rgb,0,1)
    img.pixels.foreach_set(pixels.ravel())
    img.pack()
    node=mat.node_tree.nodes.new("ShaderNodeTexImage")
    node.image=img
    return node


def grip_texture():
    rng=np.random.default_rng(500)
    y,x=np.mgrid[:512,:512]/512*65
    sites=rng.uniform(.12,.88,(65,65,2))
    ix,iy=x.astype(int),y.astype(int)
    closest=np.full(x.shape,np.inf)
    second=closest.copy()
    for dy in range(-1,2):
        for dx in range(-1,2):
            center=sites[(iy+dy)%65,(ix+dx)%65]
            distance=(x-ix-dx-center[:,:,0])**2+(y-iy-dy-center[:,:,1])**2
            second=np.minimum(second,np.maximum(distance,closest))
            closest=np.minimum(closest,distance)
    strip=(abs(y-(62 - .66*x)) > 5.4).astype(float)
    relief=(1-np.exp(-9*(second-closest)))*.7*strip
    grain=rng.normal(0,.002,x.shape)
    albedo=.021+relief*.018+grain
    shader=grip.node_tree.nodes.get("Principled BSDF")
    rgb=texture(grip,"Desert Eagle rubber albedo",albedo[:,:,None]*np.array([.94,1.0,1.06]))
    grip.node_tree.links.new(rgb.outputs["Color"],shader.inputs["Base Color"])
    du=np.roll(relief,-1,axis=1)-np.roll(relief,1,axis=1)
    dv=np.roll(relief,-1,axis=0)-np.roll(relief,1,axis=0)
    vectors=np.stack((-du*2.25,-dv*2.25,np.ones(x.shape)),axis=-1)
    vectors/=np.linalg.norm(vectors,axis=-1,keepdims=True)
    source=texture(grip,"Desert Eagle rubber normal",vectors*.5+.5,True)
    normal=grip.node_tree.nodes.new("ShaderNodeNormalMap")
    grip.node_tree.links.new(source.outputs["Color"],normal.inputs["Color"])
    grip.node_tree.links.new(normal.outputs["Normal"],shader.inputs["Normal"])


def join_part(name, pivot):
    objects=parts[name]
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        bpy.context.view_layer.objects.active=obj
        for modifier in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
        obj.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    if len(objects)>1:
        bpy.ops.object.join()
    result=bpy.context.object
    result.name=result.data.name=name
    result.data.transform(Matrix.Scale(SCALE,4) @ Matrix.Translation(-pivot))
    result.location=(pivot-ORIGIN)*SCALE
    return result


def brushed_finish(mat):
    rng = np.random.default_rng(204)
    rows = rng.normal(0, .018, (384, 1))
    grain = 1 + rows + rng.normal(0, .004, (384, 512))
    shader = mat.node_tree.nodes.get("Principled BSDF")
    color = np.asarray(shader.inputs["Base Color"].default_value[:3])
    brushed = texture(mat, mat.name + " brush", grain[:, :, None] * color)
    mat.node_tree.links.new(brushed.outputs["Color"], shader.inputs["Base Color"])


grip_texture()
brushed_finish(slide_metal)
brushed_finish(barrel_metal)
brushed_finish(frame_metal)

# The heavy fixed upper assembly has a tapered front and a visible underside near the breech.
nose=[(-60,251),(60,251),(83,272),(87,304),(81,333),(60,377),(45,391),
      (-45,391),(-60,377),(-81,333),(-87,304),(-83,272)]
neck=[(-52,274),(52,274),(72,280),(75,291),(68,302),(57,313),(43,323),
      (-43,323),(-57,313),(-68,302),(-75,291),(-72,280)]
section("Barrel","Massive muzzle shroud",[(3,[(x*.91,h) for x,h in nose]),(19,nose),
    (101,nose),(118,[(x*.95,h) for x,h in nose])],barrel_metal,4.4)
section("Barrel","Faceted barrel housing",[
    (93,[(-60,262),(60,262),(86,277),(89,299),(81,312),(62,320),(44,323),
         (-44,323),(-62,320),(-81,312),(-89,299),(-86,277)]),
    (430,[(-59,262),(59,262),(86,277),(89,298),(80,314),(65,320),(44,323),
          (-44,323),(-65,320),(-80,314),(-89,298),(-86,277)]),
    (477,neck)],barrel_metal,3.8)
barrel_turn("Visible barrel shoulder",[(431,47),(470,49),(579,48),(602,42)],297,slide_metal)
barrel_turn("Muzzle crown",[(11,44),(3,44),(-1,40),(-1,29),(0,26),(2,26)],295,bevel_metal,recess)
for side in (-1,1):
    for u in (18,41,64,87):
        cut=round_corners([(u-7,267),(u+6,264),(u+10,273),(u+8,295),
                           (u+3,307),(u-4,308),(u-8,300),(u-9,279)])
        panel("Barrel","Dark muzzle vent",cut,side*84.5,side*89.0,recess,1.2)
        panel("Barrel","Vent lip",[(u-5,305),(u+4,304),(u+8,297),(u+9,286),(u+7,304),(u+3,310)],
              side*87.0,side*89.8,bevel_metal,.75)

# Square upper deck and lower accessory rail, with separately sculpted slots.
for u in range(82,449,41):
    section("Barrel","Upper rail lug",[(u,[(-56,263),(56,263),(61,268),(-61,268)]),
        (u+3,[(-55,255),(55,255),(72,268),(-72,268)]),
        (u+31,[(-55,255),(55,255),(72,268),(-72,268)]),
        (u+34,[(-56,263),(56,263),(61,268),(-61,268)])],slide_metal,1.9)
panel("Barrel","Front sight",[(22,253),(22,238),(33,230),(43,231),(65,242),(73,252)],
      -11,11,control,2.0)

slide_side=[(113,329),(119,323),(548,323),(570,319),(583,307),(592,280),
            (593,250),(606,242),(735,241),(756,251),(845,254),(865,266),(885,288),
            (912,341),(930,373),(934,391),(925,400),(120,399),(116,387)]
for side in (-1,1):
    panel("Slide","Long slab-sided slide",slide_side,side*48,side*90,slide_metal,4.1)
    panel("Slide","Polished lower seam",[(120,391),(565,391),(591,395),(921,395),
          (923,401),(120,400)],side*82,side*90.3,bevel_metal,.8)
    for groove in range(12):
        u=617+groove*21
        panel("Slide","Angled rear serration",[(u,296),(u+5,292),(u+34,390),(u+30,394)],
              side*89.5,side*93.3,bevel_metal,1.25)
        panel("Slide","Serration shadow",[(u+5,292),(u+10,292),(u+37,390),(u+33,393)],
              side*89.9,side*90.5,rail,.5)
    turn=[(758,282),(769,276),(829,274),(847,277),(861,286),(865,300),
          (860,320),(844,331),(822,333),(800,326),(779,313),(759,307)]
    panel("Safety","Safety paddle",turn,side*90,side*104,control,4)
    side_pin("Safety","Safety axle",837,305,[(side*100,16),(side*105,15),(side*107,11)],rail)
    side_pin("Slide","Safety enamel dot",790,332,[(side*90,5),(side*92,5),(side*93,3)],red)
    side_pin("Slide","Position pin",762,332,[(side*89,4.2),(side*91,4.0)],bevel_metal)
    side_pin("Slide","Extractor recess",580,312,[(side*85,6),(side*89.5,6)],control)

rear_section=[(-65,243),(65,243),(89,261),(88,343),(74,388),(-74,388),(-88,343),(-89,261)]
section("Slide","Sculpted rear bridge",[(605,[(-56,252),(56,252),(76,268),(78,341),(66,386),(-66,386),(-78,341),(-76,268)]),
    (633,rear_section),(827,rear_section),(872,[(-60,258),(60,258),(82,277),(84,341),(72,388),(-72,388),(-84,341),(-82,277)]),
    (920,[(-48,334),(48,334),(69,344),(69,368),(64,391),(-64,391),(-69,368),(-69,344)])],slide_metal,3.3)
panel("Slide","Rear sight saddle",[(785,256),(803,246),(839,243),(849,253),(845,259)],-35,35,control,1.7)
for side in (-1,1):
    panel("Slide","Rear sight ear",[(790,251),(800,234),(824,223),(843,222),(845,244),(840,251)],
          side*14.0,side*36,control,2.1)
engraving_text("DESERT EAGLE",557,372,17.5,1,90.25)
engraving_text("DESERT EAGLE",346,372,17.5,-1,90.25)
engraving_text(".50 AE",521,390,12.6,1,90.25)
engraving_text(".50 AE",346,390,12.6,-1,90.25)

panel("Frame","Alloy frame and beavertail",[(48,397),(685,394),(931,395),(963,396),
       (997,406),(1020,418),(1023,425),(1019,428),(953,431),(924,437),(903,448),
       (887,466),(873,492),(868,519),(854,523),(836,506),(801,447),(681,446),
       (661,437),(634,432),(546,431),(519,444),(507,461),(492,465),(475,461),
       (452,443),(433,435),(68,428),(50,416)],-78,78,frame_metal,5.2)
panel("Frame","Accessory rail core",[(71,409),(443,408),(465,409),(465,424),
       (454,432),(77,435),(74,427)],-67,67,rail,3.3)
for u in range(78,440,34):
    section("Frame","Lower rail lug",[(u,[(-71,429),(71,429),(62,439),(-62,439)]),
        (u+3,[(-74,428),(74,428),(64,442),(-64,442)]),
        (u+26,[(-74,428),(74,428),(64,442),(-64,442)]),
        (u+29,[(-71,429),(71,429),(62,439),(-62,439)])],rail,1.5)

guard_ring(
    [(462,436),(490,419),(525,420),(568,420),(616,421),(657,426),(675,446),
     (684,487),(678,518),(658,540),(628,548),(523,550),(502,547),(495,539),
     (498,507),(497,485),(488,467),(474,454)],
    [(513,450),(534,441),(553,436),(575,434),(610,436),(636,444),(648,456),
     (656,485),(649,508),(635,525),(611,535),(525,538),(516,535),(512,527),
     (514,505),(513,478),(514,463),(516,456)]
)
panel("Trigger","Curved black trigger",[(604,427),(631,430),(645,445),(652,466),
      (647,495),(634,514),(617,531),(602,533),(608,522),(617,505),(620,484),
      (618,466),(613,450),(606,443)],-15,15,control,3.3)
panel("Hammer","Exposed hammer",[(909,329),(909,287),(934,282),(946,280),(952,284),
      (950,295),(936,308),(926,329),(925,360),(916,368)],-23,23,control,4)

steel_grip=[(633,519),(677,439),(806,419),(848,427),(855,476),(870,521),
    (894,569),(922,631),(944,698),(951,737),(943,759),(922,775),(891,788),
    (720,791),(692,783),(685,773),(702,734),(700,714),(678,602),(663,568),(647,546)]
panel("Frame","Angled grip casting",round_corners(steel_grip,.34),-68,68,frame_metal,6.0)
grip_outline=[(694,451),(784,445),(788,406),(818,403),(828,421),(837,463),(845,504),
    (864,538),(889,582),(908,628),(927,676),(943,725),(949,751),(928,758),
    (760,757),(744,749),(735,724),(722,661),(709,591),(698,532),(687,475),(685,461)]
grip_outline=round_corners(grip_outline,.27)
for side in (-1,1):
    center=(804,598)
    tiers=[(62,1.0),(71,1.0),(77,.985),(80,.958)]
    obj=loft("Frame","Sculpted rubber grip",[[point(side*x,center[0]+(u-center[0])*s,
        center[1]+(h-center[1])*s) for u,h in grip_outline] for x,s in tiers],rubber)
    obj.data.materials.append(grip)
    obj.data.polygons[-1].material_index=1
    uv=obj.data.uv_layers.new()
    for item in obj.data.loops:
        p=obj.data.vertices[item.vertex_index].co
        uv.data[item.index].uv=((-p.y-672)/298,(769+p.z)/367)
    side_pin("Frame","Grip medallion",799,600,[(side*79.6,30),(side*81.2,29),(side*81.7,25)],rubber)
    side_pin("Frame","Grip medallion relief",799,600,[(side*81.6,24),(side*81.9,24)],rail)
    panel("Frame","Medallion relief stripe",[(781,605),(808,584),(818,584),(791,605),(792,614),(782,613)],
          side*81.8,side*83,control,.8)
    side_pin("Frame","Fastener socket",906,670,[(side*79,11),(side*81.5,10)],recess)
    side_pin("Frame","Grip screw",906,670,[(side*80,9),(side*82.4,8),(side*83,6.8)],control)
    panel("Frame","Fastener slot",[(900,667),(902,665),(912,673),(910,675)],
          side*82.9,side*83.2,recess,.3)
    side_pin("Frame","Front frame pin",506,409,[(side*77,18),(side*80,18),(side*83,15)],control)
    side_pin("Frame","Disassembly pivot",506,444,[(side*64,14),(side*74,14),(side*79,11)],control)
    side_pin("Frame","Magazine button",662,525,[(side*67,13),(side*72,13),(side*75,10)],control)

panel("Frame","Slide stop lever",[(629,423),(637,416),(767,415),(774,421),(774,434),(769,441),
      (649,440),(636,439),(628,431)],-85,-76,control,3.4)
for index in range(4):
    h=418+index*4
    panel("Frame","Slide stop grooves",[(687,h),(768,h),(768,h+1.5),(687,h+1.5)],-86,-84.7,rail,.3)

panel("Magazine","Magazine case",[(717,588),(801,569),(851,585),(901,702),(921,753),(911,782),
      (720,784),(714,763),(729,731),(702,630)],-52,52,control,5)
panel("Magazine","Base plate",[(700,776),(717,772),(885,774),(895,784),(890,802),(728,802),
      (704,798),(688,795),(685,785)],-57,57,rail,4.1)

assemblies={
    "Frame": ORIGIN, "Slide": ORIGIN, "Barrel": ORIGIN,
    "Hammer": Vector(point(0,919,353)), "Trigger": Vector(point(0,620,438)),
    "Magazine": Vector(point(0,793,789)), "Safety": Vector(point(0,837,305)),
}
objects={part: join_part(part,pivot) for part,pivot in assemblies.items()}
objects["Safety"].parent=objects["Slide"]
for name, u, h, parent in [("FrontSightLine",40,226,"Barrel"),("RearSightLine",817,226,"Slide")]:
    marker=bpy.data.objects.new(name,None)
    bpy.context.collection.objects.link(marker)
    marker.parent=objects[parent]
    marker.location=(Vector(point(0,u,h))-ORIGIN)*SCALE

bpy.ops.export_scene.gltf(filepath=str(OUT/"desert_eagle.glb"), export_format="GLB")
