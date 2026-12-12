"""由建模客户端在名为 EmberWorkshop 的专用 Blender 场景中运行。"""
import math
from pathlib import Path

import bpy
from mathutils import Vector


scene = bpy.context.scene
if scene.name != "EmberWorkshop":
    raise RuntimeError("仅在余烬资产工作场景中生成模型")
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
bpy.context.preferences.filepaths.save_version = 0
palette = {"ink": (0.058, 0.079, 0.082), "green": (0.14, 0.25, 0.22),
           "paint": (0.42, 0.55, 0.48), "brass": (0.76, 0.48, 0.20),
           "cream": (0.76, 0.74, 0.60), "rust": (0.51, 0.22, 0.13),
           "glass": (0.14, 0.31, 0.35), "skin": (0.64, 0.44, 0.31),
           "ash": (0.38, 0.40, 0.30), "blood": (0.33, 0.10, 0.08)}
materials = {}
for key, color in palette.items():
    mat = bpy.data.materials.new(key)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    shader = next(node for node in mat.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = .83
    materials[key] = mat

parts = []
models = []


def piece(name, pos, dims, finish, shape="box", tilt=0):
    if shape == "box":
        bpy.ops.mesh.primitive_cube_add(size=1)
    elif shape == "round":
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=.5, depth=1)
    else:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=.5)
    obj = bpy.context.object
    obj.name = name
    obj.location = pos
    obj.dimensions = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.y = tilt
    obj.data.materials.append(materials[finish])
    parts.append(obj)
    return obj


def export(name):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    obj = bpy.context.object
    obj.name = name
    scene.cursor.location = Vector((0, 0, 0))
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.export_scene.gltf(filepath=str(Path(EXPORT_DIR) / (name + ".glb")),
                              export_format="GLB", use_selection=True)
    obj.location.x = len(models) % 7 * 3.0
    obj.location.y = len(models) // 7 * 3.0
    models.append(name)
    parts.clear()


def export_actor(name):
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    groups = {"Torso": []}
    for obj in parts:
        label = obj.name.split(".")[0]
        side = "R" if obj.location.x > 0 else "L"
        key = "Torso"
        if label in ("Boot", "Leg", "Knee"):
            key = "Leg" + side
        elif label in ("Sleeve", "Hand"):
            key = "Arm" + side
        groups.setdefault(key, []).append(obj)
    objects = [root]
    for key, meshes in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for obj in meshes:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = meshes[0]
        bpy.ops.object.join()
        chunk = bpy.context.object
        pivot = bpy.data.objects.new(key, None)
        bpy.context.collection.objects.link(pivot)
        pivot.parent = root
        x = 1 if key.endswith("R") else -1
        if key.startswith("Leg"):
            pivot.location = (x*.115,0,.73)
        elif key.startswith("Arm"):
            pivot.location = (x*.26,0,1.31)
        bpy.context.view_layer.update()
        transform = chunk.matrix_world.copy()
        chunk.parent = pivot
        chunk.matrix_world = transform
        chunk.name = name + "_" + key
        objects.extend([pivot,chunk])
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = root
    bpy.ops.export_scene.gltf(filepath=str(Path(EXPORT_DIR)/(name+".glb")),
                              export_format="GLB", use_selection=True)
    root.location.x = len(models) % 7 * 3.0
    root.location.y = len(models) // 7 * 3.0
    models.append(name)
    parts.clear()


def box(pos, dims, finish):
    return piece("Panel", pos, dims, finish)


for kind, coat in [("rider","brass"),("nurse","cream"),("mechanic","green"),
                   ("guard","ink"),("teacher","paint"),("walker","ash"),
                   ("screamer","blood"),("bloater","rust")]:
    undead = kind in ("walker","screamer","bloater")
    wide = 1.36 if kind == "bloater" else 1
    for side in (-1, 1):
        x = side * .115 * wide
        piece("Boot", (x,.035,.095), (.185,.31,.19), "ink", "oval")
        piece("Leg", (x,0,.44), (.20,.22,.70), "ink", "round", side*.04)
        piece("Sleeve", (side*.29*wide,0,1.12), (.17,.22,.39), coat,"oval", side*.15)
        piece("Hand", (side*.335*wide,.045,.88), (.13,.16,.26), "ash" if undead else "skin","oval",side*.12)
    piece("Jacket",(0,0,1.03),(.56*wide,.36*wide,.72),coat,"oval")
    piece("Head",(0,.035,1.57),(.32,.31,.39),"ash" if undead else "skin","oval",.13 if undead else 0)
    piece("Hair",(0,0,1.72),(.33,.32,.16),"rust" if kind=="screamer" else "ink","oval")
    for side in (-1, 1):
        box((side*.063,.17,1.60),(.048,.018,.023),"ink")
        piece("Knee",(side*.115*wide,.092,.47),(.14,.085,.17),"green" if not undead else "ink","oval")
    piece("Collar",(0,.006,1.39),(.32,.31,.10),"ink","round")
    if not undead:
        box((0,-.20,1.07),(.34,.14,.40),"green")
        for side in (-1,1):
            box((side*.16,.145,1.16),(.04,.04,.38),"ink")
    if kind == "nurse":
        box((0,.18,1.20),(.17,.025,.045),"rust")
        box((0,.18,1.20),(.05,.026,.15),"rust")
    if kind == "rider":
        piece("Helmet",(0,.02,1.75),(.37,.37,.18),"brass","oval")
    if kind == "guard":
        box((0,.055,1.76),(.34,.38,.075),"green")
    if kind == "teacher":
        for side in (-1,1):
            box((side*.073,.17,1.60),(.11,.035,.065),"ink")
    if kind == "mechanic":
        box((.15,.16,1.12),(.115,.035,.13),"brass")
    if undead:
        box((-.09,.14,1.18),(.11,.04,.22),"blood")
    export_actor(kind)

box((0,0,.12),(.84,.68,.24),"ink")
piece("Tank",(0,0,.78),(.67,.53,1.34),"rust","round")
box((0,0,1.60),(.84,.58,.74),"cream")
box((0,-.31,1.70),(.62,.035,.28),"ink")
for x in (-.18,0,.18):
    box((x,-.34,1.69),(.095,.025,.12),"paint")
box((.41,-.13,1.10),(.05,.08,.68),"ink")
export("fuel_pump")

for kind, finish in [("med_case","cream"),("tool_chest","rust"),("food_crate","green"),
                     ("radio_case","paint"),("supply_box","brass")]:
    box((0,0,.32),(.86,.58,.62),finish)
    box((0,0,.65),(.91,.63,.09),"ink")
    for x in (-.32,.32):
        box((x,-.302,.42),(.065,.045,.38),"brass")
    box((0,-.322,.38),(.23,.034,.065),"cream" if kind!="med_case" else "rust")
    if kind=="med_case":
        box((0,-.324,.38),(.07,.034,.22),"rust")
    export(kind)

for name, coat in [("market_awning","rust"),("clinic_awning","paint"),("apartment_awning","brass")]:
    for i in range(7):
        x=(i-3)*.52
        box((x,0,2.5),(.52,1.55,.10),coat if i%2==0 else "cream")
        box((x,-.74,2.32),(.52,.09,.30),coat if i%2==0 else "cream")
    for x in (-1.7,1.7):
        box((x,-.58,1.18),(.07,.07,2.36),"ink")
    export(name)

box((0,0,.62),(1.88,3.85,.63),"green")
box((0,.22,1.20),(1.82,2.87,.67),"paint")
box((0,.18,1.66),(1.76,2.77,.28),"cream")
for side in (-1,1):
    for y in (-1.15,1.1):
        wheel=piece("Wheel",(side*.90,y,.36),(.57,.57,.24),"ink","round")
        wheel.rotation_euler.y=math.pi/2
    for y in (-.65,.27,1):
        box((side*.916,y,1.38),(.025,.57,.34),"glass")
for y in (-1.24,1.67):
    box((0,y,1.37),(1.58,.04,.33),"glass")
for x in (-.64,.64):
    box((x,-1.95,.70),(.30,.035,.12),"cream")
export("van")
for name in ("bollard","drum","lamp","bench","barrier","shelf","antenna","generator"):
    if name=="bollard":
        piece("Post",(0,0,.43),(.25,.25,.86),"brass","round")
        piece("Band",(0,0,.54),(.26,.26,.13),"ink","round")
    elif name=="drum":
        piece("Barrel",(0,0,.5),(.68,.68,1),"rust","round")
        for z in (.17,.76):
            piece("Band",(0,0,z),(.71,.71,.055),"ink","round")
    elif name=="lamp":
        box((0,0,1.9),(.10,.10,3.8),"green")
        box((0,-.37,3.76),(.17,.84,.12),"ink")
        box((0,-.69,3.68),(.34,.45,.08),"cream")
    elif name=="bench":
        box((0,0,.47),(1.65,.49,.12),"rust")
        box((0,.23,.79),(1.65,.08,.50),"rust")
        for x in (-.58,.58):
            box((x,0,.22),(.11,.42,.44),"ink")
    elif name=="barrier":
        for x in (-.58,.58):
            box((x,0,.44),(.13,.36,.88),"ink")
        box((0,0,.70),(1.85,.14,.28),"brass")
        for x in (-.58,0,.58):
            box((x,-.08,.70),(.18,.035,.27),"ink")
    elif name=="shelf":
        for x in (-.68,.68):
            box((x,0,.84),(.065,.51,1.68),"ink")
        for z in (.18,.86,1.65):
            box((0,0,z),(1.42,.53,.065),"paint")
    elif name=="antenna":
        box((0,0,1.5),(.075,.075,3),"ink")
        for i in range(5):
            box((0,0,2+i*.20),(1.12-i*.17,.045,.04),"cream")
    else:
        box((0,0,.38),(1.18,.65,.76),"green")
        for i in range(5):
            box(((i-2)*.17,-.34,.40),(.08,.03,.33),"ink")
    export(name)

def branch(start, end, radius, finish):
    axis = Vector(end)-Vector(start)
    obj = piece("Limb",(Vector(start)+Vector(end))*.5,(radius,radius,axis.length),finish,"round")
    obj.rotation_euler = axis.to_track_quat("Z","Y").to_euler()


for species in ("poplar","dead_tree","scrub"):
    small = species=="scrub"
    h = 1.15 if small else 4.2
    branch((0,0,0),(.11,0,h),.12 if small else .32,"ink")
    for i in range(7):
        ang = i*2.41
        tip=(math.cos(ang)*h*.35,math.sin(ang)*h*.27,h*(.64+.064*i))
        mid=(tip[0]*.55,tip[1]*.55,tip[2]-.25*h)
        branch((.05,0,h*(.28+.029*i)),mid,.055 if small else .14,"ink")
        branch(mid,tip,.033 if small else .075,"ink")
        if species!="dead_tree":
            piece("Leaves",tip,(h*.48,h*.43,h*.40),"green" if i%2 else "ash","oval")
    export(species)

for i in range(10):
    ang=i*2.4
    branch((math.cos(ang)*.15,math.sin(ang)*.14,0),
           (math.cos(ang)*.37,math.sin(ang)*.28,.22+(i%4)*.07),.039,"ash")
export("grass")
for i in range(4):
    box(((i-1.5)*.25,0,.12),(.20,.85,.06),"rust")
for y in (-.32,.32):
    box((0,y,.045),(1.08,.13,.09),"ink")
export("pallet")
box((0,0,.40),(1.05,.40,.8),"cream")
for i in range(8):
    box((-.31+i*.09,-.208,.40),(.043,.024,.56),"ink")
export("ac_unit")
for side in (-1,1):
    for y in (-.32,.32):
        piece("Wheel",(side*.22,y,.11),(.11,.17,.17),"ink","oval")
    branch((side*.22,-.36,.17),(side*.22,.34,.82),.047,"paint")
    branch((side*.22,.34,.82),(side*.22,.50,.94),.047,"paint")
    for z in (.45,.59,.73):
        box((side*.255,0,z),(.035,.75,.033),"paint")
box((0,0,.43),(.52,.72,.06),"green")
box((0,.50,.94),(.54,.055,.055),"rust")
export("cart")
piece("Stand",(0,0,.42),(.24,.24,.84),"rust","round")
piece("Cap",(0,0,.86),(.34,.34,.16),"rust","oval")
for side in (-1,1):
    box((side*.16,0,.63),(.16,.16,.15),"brass")
export("hydrant")
box((0,0,.9),(.08,.08,1.8),"ink")
box((0,0,1.73),(.86,.09,.52),"green")
box((0,-.055,1.73),(.5,.02,.045),"cream")
export("waymark")
for i in range(6):
    box(((i%3-1)*.31,(i//3-.5)*.29,.15),(.28,.26,.3),"rust" if i%2 else "brass")
export("parcel_stack")

bpy.ops.wm.save_as_mainfile(filepath=BLEND_FILE, compress=True)
print("EMBER_MODELS_READY",len(models), ",".join(models))
