import bpy
import os
import runpy
from pathlib import Path

ROOT = Path(__file__).resolve().parent
TEMP_GLB = ROOT / "_raider_base_tmp.glb"
OUT = ROOT / "raider.glb"
os.environ["TOBIAS_PLAYER_GLB"] = str(TEMP_GLB)

# Build a distinct hostile material variant from the original humanoid topology and rig, then create an
# independent raider material variant with a more hostile red/orange palette.
PLAYER_SOURCE = ROOT.parents[1] / "player" / "build_player.py"
runpy.run_path(str(PLAYER_SOURCE))

palette = {
    "Jacket | graphite technical fabric": (0.16, 0.035, 0.045, 1.0),
    "Jacket | muted teal panels": (0.42, 0.075, 0.045, 1.0),
    "Tech | cyan emissive": (1.0, 0.18, 0.035, 1.0),
    "Hardware | brushed alloy": (0.28, 0.19, 0.14, 1.0),
    "Boots | reinforced black leather": (0.018, 0.018, 0.025, 1.0),
}
for material_name, color in palette.items():
    material = bpy.data.materials.get(material_name)
    if material and material.use_nodes:
        shader = material.node_tree.nodes.get("Principled BSDF")
        if shader:
            shader.inputs["Base Color"].default_value = color
            if "Tech" in material_name:
                shader.inputs["Emission Color"].default_value = color
                shader.inputs["Emission Strength"].default_value = 1.8

rig = next((obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE"), None)
if rig is None:
    raise RuntimeError("Raider rig was not generated.")
rig.name = "TobiasCity_RaiderRig"
for obj in bpy.context.scene.objects:
    if obj.type == "MESH":
        obj.name = "Raider_" + obj.name

bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
for obj in bpy.context.scene.objects:
    if obj.type == "MESH":
        obj.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.export_scene.gltf(
    filepath=str(OUT),
    export_format="GLB",
    use_selection=True,
    export_apply=True,
    export_animations=True,
    export_nla_strips=True,
    export_skins=True,
    export_materials="EXPORT",
)
if TEMP_GLB.exists():
    TEMP_GLB.unlink()
print("RAIDER_GLB_CREATED", OUT)
