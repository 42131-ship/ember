"""城郊建筑网格。建模尺寸以 Godot 的米为单位，导出时转换到 Blender 坐标。"""
import json
import math
import random
from pathlib import Path
import bpy
from mathutils import Vector

out = Path(EXPORT_DIR)
street = out.parent
catalog = json.loads((street / "finishes/catalog.json").read_text("utf8"))
catalog["ShopPrint"]=("neighbourhood","#ffffff",1,0)
catalog["Traces"]=("traces","#ffffff",1,0)
for key,color,scale in [("Transit","#4c6559",.66),("Satchel","#b39c78",.55),("Selvedge","#d3bb91",.36),("WetHair","#413a33",.26),("Stained","#936457",.38)]:
    catalog[key]=("cloth",color,scale,.48)
for extra in ["Courier","Medic","Mature","CourierHair"]:
    catalog[extra]=(extra,"#594635" if extra=="CourierHair" else "#ece8df",1,0)
bpy.context.preferences.filepaths.save_version = 0
if bpy.context.scene.name != "EmberWorkshop":
    raise RuntimeError("需要独立的余烬建模场景")
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
mats = {}
for name, (source, color, tiling, relief) in catalog.items():
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = tuple(pow(int(color[j:j+2],16)/255,2.2) for j in (1,3,5)) + (1,)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type=="BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = mat.diffuse_color
    bsdf.inputs["Roughness"].default_value = .82
    mats[name]=mat

def xyz(v):
    return (v[0], -v[2], v[1])

def region(col,row,cols,rows):
    # 半像素内缩以抑制远景 mip 边缘串色。
    g=.0015
    return (col/cols+g, 1-(row+1)/rows+g, (col+1)/cols-g, 1-row/rows-g)

def sign_uv(index):
    return region(index%2,index//2,2,8)

def paper_uv(index):
    return region(index%4,2+index//4,4,4)

class Batch:
    def __init__(self, seed):
        self.verts=[]; self.faces=[]; self.uvs=[]; self.slots=[]; self.shades=[]; self.smooth=[]
        self.rng=random.Random(seed)
        self.names=[]
        self.skyline=False

    def face(self, vs, mat, uv=None, shade=1.0, smooth=False):
        vs=[Vector(p) for p in vs]
        n=(vs[1]-vs[0]).cross(vs[2]-vs[0])
        if n.length_squared < 1e-12: return
        if uv is None:
            axis=max(range(3),key=lambda i:abs(n[i])); inv=1/catalog[mat][2]
            if axis==1: uv=[(p.x*inv, -p.z*inv) for p in vs]
            elif axis==0:uv=[(-p.z*inv if n.x>0 else p.z*inv,p.y*inv) for p in vs]
            else:uv=[(p.x*inv if n.z>0 else -p.x*inv,p.y*inv) for p in vs]
        first=len(self.verts)
        self.verts.extend(xyz(p) for p in vs)
        self.faces.append(tuple(range(first,first+len(vs))))
        self.uvs.extend(uv)
        colors=[shade]*len(vs) if isinstance(shade,(float,int)) else shade
        if self.skyline:
            pigment={"Glass":"#40535b","Soot":"#383e3d","Stucco":"#aaa698","Cement":"#85867e",
                     "Brick":"#8a7566","Steel":"#586060","Oxide":"#776354","Ivory":"#aaa79b"}[mat]
            rgb=tuple(v/255 for v in bytes.fromhex(pigment[1:]))
            colors=[tuple(channel*value for channel in rgb) for value in colors]
            mat="Skyline"
        if mat not in self.names:self.names.append(mat)
        self.slots.append(self.names.index(mat))
        self.shades.extend(colors)
        self.smooth.append(smooth)

    def box(self, x,y,z, w,h,d, mat="Cement", tint=1.0, yaw=0, roll=0):
        cs,sn=math.cos(yaw),math.sin(yaw);cr,sr=math.cos(roll),math.sin(roll)
        pts=[]
        for a,b,c in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]:
            u,v,s=a*w*.5,b*h*.5,c*d*.5
            u,v=u*cr-v*sr,v*cr+u*sr
            pts.append((x+u*cs+s*sn,y+v,z+s*cs-u*sn))
        for ids,k in [((0,3,2,1),.96),((4,5,6,7),1),((0,4,7,3),.94),((1,2,6,5),.97),((3,7,6,2),1.0),((0,1,5,4),.74)]:
            self.face([pts[i] for i in ids],mat,shade=k*tint)

    def panel(self,x,y,z,w,h,mat,rect, yaw=0,lean=0, tint=1.0):
        right=Vector((math.cos(yaw),0,-math.sin(yaw)))*w*.5
        up=Vector((math.sin(lean),math.cos(lean),0))*h*.5
        c=Vector((x,y,z));u,v,U,V=rect
        self.face([c-right-up,c+right-up,c+right+up,c-right+up],mat,[(u,v),(U,v),(U,V),(u,V)],tint)

    def tube(self,a,b,r,mat="Steel",r2=None,sides=7,tint=1):
        a,b=Vector(a),Vector(b);direction=(b-a).normalized()
        if direction.length<.5:return
        u=direction.cross(Vector((.15,.90,.23))).normalized()
        v=direction.cross(u).normalized()
        ends=[]
        for p,radius in [(a,r),(b,r if r2 is None else r2)]:
            ends.append([p+radius*(u*math.cos(i*math.tau/sides)+v*math.sin(i*math.tau/sides)) for i in range(sides)])
        for i in range(sides):
            j=(i+1)%sides
            self.face([ends[0][i],ends[0][j],ends[1][j],ends[1][i]],mat,shade=tint)
        self.face(list(reversed(ends[0])),mat,shade=tint)
        self.face(ends[1],mat,shade=tint)

    def cable(self,a,b,drop,r=.019,mat="Soot",segments=8):
        a,b=Vector(a),Vector(b);prev=a
        for j in range(1,segments+1):
            t=j/segments;p=a.lerp(b,t)-Vector((0,4*drop*t*(1-t),0))
            self.tube(prev,p,r,mat,sides=5);prev=p

    def rings(self, rings, mat, count=16, tint=1.0):
        loops=[]
        for x,y,z,rx,rz in rings:
            loops.append([(x+rx*math.cos(i*math.tau/count),y,z+rz*math.sin(i*math.tau/count)) for i in range(count)])
        for lo,hi in zip(loops,loops[1:]):
            for i in range(count):
                j=(i+1)%count
                self.face([lo[j],lo[i],hi[i],hi[j]],mat,shade=tint,smooth=True)
        self.face(loops[0],mat,shade=tint);self.face(list(reversed(loops[-1])),mat,shade=tint)

    def object(self,name):
        mesh=bpy.data.meshes.new(name)
        indices={}
        remap=[]
        for vertex in self.verts:
            key=tuple(round(v,6) for v in vertex)
            remap.append(indices.setdefault(key,len(indices)))
        mesh.from_pydata(list(indices),[],[tuple(remap[i] for i in face) for face in self.faces])
        for key in self.names:mesh.materials.append(mats[key])
        mesh.polygons.foreach_set("material_index",self.slots)
        mesh.polygons.foreach_set("use_smooth",self.smooth)
        uv=mesh.uv_layers.new(name="Map")
        uv.data.foreach_set("uv",[a for pair in self.uvs for a in pair])
        occlusion=mesh.color_attributes.new(name="SurfacePatina",type="BYTE_COLOR",domain="CORNER")
        rgba=[]
        for shade in self.shades:
            rgba.extend((*shade,1) if isinstance(shade,tuple) else (shade,shade,shade,1))
        occlusion.data.foreach_set("color_srgb",rgba)
        mesh.update()
        obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj)
        return obj

def export_nodes(name, objects, grid):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:obj.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    bpy.ops.export_scene.gltf(filepath=str(out/(name+".glb")),export_format="GLB",use_selection=True,
                              export_vertex_color="ACTIVE",export_all_vertex_colors=False)
    for obj in objects:
        if not obj.parent:obj.location+=Vector((grid[0],grid[1],0))

def distant_copy(source):
    # 远距离保留建筑轮廓与招牌图集，将小五金、污渍和窗面材质合批。
    lookup={"Glass":"#364c55","Stain":"#504837","Foliage":"#53644d","Pilot":"#edbf82"}
    low=Batch(0)
    for i,face in enumerate(source.faces):
        name=source.names[source.slots[i]]
        if name in ("Stain","Foliage"):
            continue
        points=[Vector(source.verts[j]) for j in face]
        extent=max((points[j]-points[0]).length for j in range(1,len(points)))
        if extent<.33:
            continue
        mat="Print" if name=="Print" else "Skyline"
        tint=tuple(v/255 for v in bytes.fromhex(lookup.get(name,catalog[name][1])[1:]))
        # 转回建模坐标，沿用原面的 UV 与朝向。
        coords=[(p.x,p.z,-p.y) for p in points]
        low.face(coords,mat,[source.uvs[j] for j in face],
                 [source.shades[j] if mat=="Print" else tuple(k*source.shades[j] for k in tint) for j in face])
    return low

def finish_blend():
    # GLB 保留表面名，Godot 的共享材质只导入一份照片。源场景内嵌同一组贴图。
    textures={}
    def image(name,linear=False):
        key=(name,linear)
        if key not in textures:
            img=bpy.data.images.load(str(street/"surfaces"/name),check_existing=True)
            img.colorspace_settings.name="Non-Color" if linear else "sRGB"
            img.pack()
            # 内嵌纹理的文件名也使用相对路径，方便在其他电脑解包。
            img.use_fake_user=True
            for packed in img.packed_files:
                packed.filepath=bpy.path.relpath(img.filepath,start=str(Path(BLEND_FILE).parent))
            textures[key]=img
        return textures[key]
    for name,(source,hexcol,scale,strength) in catalog.items():
        mat=mats[name];nodes=mat.node_tree.nodes;links=mat.node_tree.links
        bsdf=next(n for n in nodes if n.type=="BSDF_PRINCIPLED")
        if not source:continue
        tex=nodes.new("ShaderNodeTexImage");tex.image=image(source+(".png" if source in ("marks","foliage","CourierHair","traces") else ".jpg"))
        mix=nodes.new("ShaderNodeMixRGB");mix.blend_type="MULTIPLY";mix.inputs[0].default_value=1
        mix.inputs[2].default_value=mat.diffuse_color
        links.new(tex.outputs["Color"],mix.inputs[1]);links.new(mix.outputs[0],bsdf.inputs["Base Color"])
        if source in ("marks","foliage","CourierHair","traces"): links.new(tex.outputs["Alpha"],bsdf.inputs["Alpha"])
        if strength:
            normal=nodes.new("ShaderNodeTexImage");normal.image=image(source+"_n.jpg",True)
            bump=nodes.new("ShaderNodeNormalMap");bump.inputs["Strength"].default_value=strength
            links.new(normal.outputs["Color"],bump.inputs["Color"]);links.new(bump.outputs[0],bsdf.inputs["Normal"])
            rough=nodes.new("ShaderNodeTexImage");rough.image=image(source+"_r.jpg",True)
            links.new(rough.outputs["Color"],bsdf.inputs["Roughness"])
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_FILE,compress=True)
