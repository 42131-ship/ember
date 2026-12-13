"""使用 Quaternius 的标准人形骨架绑定幸存者和感染者，分别导出动作。"""
import math
from pathlib import Path
import bpy
from mathutils import Matrix, Vector

folder = Path(BLEND_FILE).parent
bpy.context.preferences.filepaths.save_version=0
if bpy.context.scene.name!="EmberWorkshop":raise RuntimeError("需要独立建模场景")
out = folder.parents[1] / "mobile/assets/street/models"
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
bpy.ops.import_scene.gltf(filepath=str(folder/"motion/motion.gltf"))
template = next(obj for obj in bpy.context.scene.objects if obj.type=="ARMATURE")
actions = {action.name: action for action in bpy.data.actions}
clips = {"idle":"Idle_Loop","walk":"Walk_Loop","jog":"Jog_Fwd_Loop","search":"PickUp_Table",
         "hit":"Hit_Chest","roll":"Roll","swing":"Sword_Attack","aim":"Pistol_Aim_Neutral",
         "shoot":"Pistol_Shoot","down":"Death01","low":"Fixing_Kneeling",
         "listen":"Idle_Talking_Loop","cautious":"Crouch_Fwd_Loop","standby":"Crouch_Idle_Loop"}
infected_clips={"idle":"Idle_Loop","walk":"Walk_Loop","jog":"Jog_Fwd_Loop","drag":"Walk_Formal_Loop",
                "rush":"Sprint_Loop","hunch":"Crouch_Idle_Loop","stumble":"Hit_Head",
                "hit":"Hit_Chest","lunge":"Punch_Cross","swipe":"Punch_Jab","reach":"Push_Loop",
                "down":"Death01"}
# Blender 的原动作面朝 -Y，城南电台的美术坐标面朝 +Y。
turn = Matrix.Rotation(math.pi,4,"Z")
V = Vector

def weights(height, levels):
    """各分段在关节上下连续混合，同位置的相邻网格获得相同权重。"""
    for low,high,below,above in levels:
        if height<low:
            return [(below,1)]
        if height<high:
            t=(height-low)/(high-low)
            t=t*t*(3-2*t)
            return [(below,1-t),(above,t)]
    return [(levels[-1][3],1)]

def bind_actor(name):
    before=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(out/(name+".glb")))
    imported=set(bpy.data.objects)-before
    rig=template.copy()
    rig.data=template.data.copy()
    rig.animation_data_clear()
    rig.name=name+"_rig"
    bpy.context.collection.objects.link(rig)
    rig.matrix_world=turn @ template.matrix_world
    groups={}
    for side,sign in [("L",1),("R",-1)]:
        # 顶点先转入动作库面向；左右手以人物自身定义。
        def p(x,y,z):
            return V((sign*x,y,z))
        anchors={"thigh":p(.112,.014,.79),"shin":p(.112,.005,.46),"foot":p(.112,.015,.11),
                 "toe":p(.112,-.125,.038),"shoulder":p(.11,0,1.40),
                 "upper_arm":p(.247,.006,1.351),"forearm":p(.320,.022,1.082),
                 "hand":p(.304,-.082,.85)}
        for key,src in anchors.items():
            bone=rig.data.bones["DEF-"+key+"."+side]
            frm=anchors.get({"upper_arm":"forearm","forearm":"hand","thigh":"shin","shin":"foot"}.get(key))
            rot=Matrix.Identity(3)
            if frm is not None or key=="hand":
                vec=(frm-src) if frm is not None else V((sign*.008,-.05,-.13))
                rot=vec.normalized().rotation_difference((bone.tail_local-bone.head_local).normalized()).to_matrix()
            groups[bone.name]=(src,bone.head_local.copy(),rot)
    pieces=[]
    for obj in sorted(imported,key=lambda o:o.name):
        if obj.type!="MESH":
            continue
        part=obj.name.rsplit("_",1)[-1].split(".")[0]
        mw=turn @ obj.matrix_world.copy()
        obj.parent=None
        obj.matrix_world=Matrix.Identity(4)
        obj.parent=rig
        obj.matrix_parent_inverse=Matrix.Identity(4)
        obj.matrix_basis=Matrix.Identity(4)
        side="L" if part.endswith("L") else "R"
        # 旧模型的 L 在原始 x 负侧，转向后正好是标准骨架的 L。
        for v in obj.data.vertices:
            pos=mw @ v.co
            h=pos.z
            if part.startswith(("Arm","Fore")):
                pairs=weights(h,[(.80,.88,"hand","forearm"),(1.035,1.13,"forearm","upper_arm"),
                                  (1.35,1.43,"upper_arm","shoulder")])
            elif part.startswith("Leg"):
                pairs=weights(h,[(.09,.17,"foot","shin"),(.398,.523,"shin","thigh")])
            else:
                pairs=weights(h,[(.89,1.02,"hips","spine.001"),(1.09,1.18,"spine.001","spine.002"),
                                 (1.23,1.33,"spine.002","spine.003"),(1.43,1.49,"spine.003","neck"),
                                 (1.49,1.53,"neck","head")])
            dest=V((0,0,0))
            for k,w in pairs:
                bone="DEF-"+k+("."+side if part!="Torso" else "")
                vg=obj.vertex_groups.get(bone)
                if vg is None:vg=obj.vertex_groups.new(name=bone)
                vg.add([v.index],w,"REPLACE")
                if bone in groups:
                    old,new,rot=groups[bone]
                    dest+=(new+rot@(pos-old))*w
                else:
                    dest+=(pos+V((0,.014,.075)))*w
            v.co=dest
        obj.data.update()
        mod=obj.modifiers.new("骨骼蒙皮","ARMATURE")
        mod.object=rig
        pieces.append(obj)
    for obj in imported:
        if obj.type!="MESH":bpy.data.objects.remove(obj,do_unlink=True)
    # 合成一个带材质分面的网格，统一骨骼与材质槽。
    bpy.ops.object.select_all(action="DESELECT")
    for obj in pieces:obj.select_set(True)
    bpy.context.view_layer.objects.active=pieces[0]
    bpy.ops.object.join()
    body=bpy.context.view_layer.objects.active
    body.name=name+"_body"
    for slot in body.material_slots:
        if slot.material:
            key=slot.material.name.split(".")[0]
            mat=bpy.data.materials.get(key)
            if mat:slot.material=mat
    tracks=rig.animation_data_create().nla_tracks
    infected=name in ("walker","screamer","bloater")
    for label,source in (infected_clips if infected else clips).items():
        action=actions[source]
        track=tracks.new()
        track.name=label
        strip=track.strips.new(label,0,action)
        strip.action_slot=action.slots[0]
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.export_scene.gltf(filepath=str(out/(name+"_skin.glb")),use_selection=True,
        export_format="GLB",export_animation_mode="NLA_TRACKS",export_anim_slide_to_zero=True,
        export_vertex_color="ACTIVE",export_all_vertex_colors=False)
    for t in tracks:t.mute=True
    rig.animation_data.action=actions["Idle_Loop"]
    rig.animation_data.action_slot=actions["Idle_Loop"].slots[0]
    return rig

crew=[bind_actor(name) for name in ["rider","nurse","mechanic","guard","teacher","walker","screamer","bloater"]]
for index,rig in enumerate(crew):
    rig.location.x=1.1*index
for obj in list(bpy.context.scene.objects):
    if obj==template or obj.parent==template:
        bpy.data.objects.remove(obj,do_unlink=True)
bpy.context.scene.frame_set(1)
bpy.ops.wm.save_as_mainfile(filepath=BLEND_FILE,compress=True)
print("EMBER_MODELS_READY",len(crew),"survivors")
