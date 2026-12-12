"""用 Blender 后台模式生成样件和运行时模型。"""

import math
from pathlib import Path

import bpy


ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "art" / "blender" / "service_door.blend"
EXPORT = ROOT / "mobile" / "assets" / "service_door.glb"


def material(name, color, metallic, roughness):
    result = bpy.data.materials.new(name)
    result.diffuse_color = (*color, 1.0)
    result.use_nodes = True
    principled = result.node_tree.nodes.get("Principled BSDF")
    principled.inputs["Base Color"].default_value = (*color, 1.0)
    principled.inputs["Metallic"].default_value = metallic
    principled.inputs["Roughness"].default_value = roughness
    return result


def empty(name, parent=None, location=(0, 0, 0)):
    result = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(result)
    result.parent = parent
    result.location = location
    return result


def box(name, location, size, finish, parent, bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1)
    result = bpy.context.object
    result.name = name
    result.parent = parent
    result.location = location
    result.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    result.data.materials.append(finish)
    if bevel:
        modifier = result.modifiers.new("Edge highlight", "BEVEL")
        modifier.width = bevel
        modifier.segments = 1
        modifier = result.modifiers.new("Face normals", "WEIGHTED_NORMAL")
        modifier.keep_sharp = True
    return result


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1
    scene.render.fps = 30
    scene.frame_start = 1
    scene.frame_end = 19

    frame = material("Powder-coated steel", (0.075, 0.082, 0.077), 0.35, 0.72)
    enamel = material("Weathered enamel", (0.26, 0.31, 0.19), 0.18, 0.8)
    steel = material("Bare steel", (0.35, 0.38, 0.34), 0.55, 0.53)
    amber = material("Warning paint", (0.65, 0.30, 0.075), 0.1, 0.75)
    root = empty("ServiceDoor")
    hinge = empty("DoorHinge", root, (-0.47, 0, 0))

    for side, x in (("Left", -0.55), ("Right", 0.55)):
        box(f"{side} jamb", (x, 0, 1.105), (0.12, 0.22, 2.21), frame, root, 0.012)
    box("Head jamb", (0, 0, 2.17), (1.22, 0.22, 0.12), frame, root, 0.012)
    box("Door leaf", (0.47, 0, 1.066), (0.94, 0.075, 2.06), enamel, hinge, 0.015)
    for side, y in (("Front", -0.046), ("Rear", 0.046)):
        box(f"{side} kick plate", (0.47, y, 0.22), (0.85, 0.015, 0.27), steel, hinge, 0.005)
        box(f"{side} lock plate", (0.8, y, 1.015), (0.10, 0.019, 0.27), frame, hinge, 0.006)
        box(f"{side} lever", (0.77, y * 1.65, 1.06), (0.14, 0.055, 0.035), steel, hinge, 0.007)
        box(f"{side} warning stripe", (0.47, y, 1.43), (0.82, 0.013, 0.045), amber, hinge, 0.004)
    for index, z in enumerate((0.3, 1.07, 1.86), start=1):
        box(f"Hinge barrel {index}", (0.007, 0.046, z), (0.042, 0.06, 0.145), steel, hinge, 0.011)

    for frame_index, angle in ((1, 0), (19, 100)):
        hinge.rotation_euler.z = math.radians(angle)
        hinge.keyframe_insert(data_path="rotation_euler", index=2, frame=frame_index)
    hinge.animation_data.action.name = "DoorSwing"
    scene.frame_set(1)

    # 让打开源文件时的选择和视图便于检查转轴。
    bpy.ops.object.select_all(action="DESELECT")
    hinge.select_set(True)
    bpy.context.view_layer.objects.active = hinge
    bpy.context.preferences.filepaths.save_version = 0
    SOURCE.parent.mkdir(parents=True, exist_ok=True)
    EXPORT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE), compress=True)
    bpy.ops.export_scene.gltf(
        filepath=str(EXPORT),
        export_format="GLB",
        export_apply=True,
        export_animation_mode="ACTIONS",
        export_animations=True,
    )
    print(f"EMBER_DOOR_EXPORTED {EXPORT.stat().st_size} bytes")


if __name__ == "__main__":
    main()
