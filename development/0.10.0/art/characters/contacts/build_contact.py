import bpy
import os
import runpy
from pathlib import Path

ROOT = Path(__file__).resolve().parent
CONTACT_ID = os.environ.get("TOBIAS_CONTACT_ID", "").strip().lower()
OUT = Path(os.environ.get("TOBIAS_CONTACT_GLB", str(ROOT / f"{CONTACT_ID}.glb")))
PLAYER_SOURCE = ROOT.parent / "player" / "build_player.py"
if CONTACT_ID not in {"maya", "dr_icaro", "razor"}:
    raise RuntimeError("TOBIAS_CONTACT_ID must be maya, dr_icaro or razor")

# Reuse the original Tobias City humanoid rig and six gameplay clips as the
# common production base; each contact receives its own materials and authored props.
os.environ["TOBIAS_PLAYER_GLB"] = str(OUT)
runpy.run_path(str(PLAYER_SOURCE))

rig = next((obj for obj in bpy.context.scene.objects if obj.type == "ARMATURE"), None)
if rig is None:
    raise RuntimeError("Contact rig was not generated.")

def recolor(name, color, metallic=None, roughness=None, emission=None):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
    mat.diffuse_color = (*color, 1.0)
    shader = mat.node_tree.nodes.get("Principled BSDF") if mat.use_nodes else None
    if shader:
        shader.inputs["Base Color"].default_value = (*color, 1.0)
        if metallic is not None:
            shader.inputs["Metallic"].default_value = metallic
        if roughness is not None:
            shader.inputs["Roughness"].default_value = roughness
        if emission is not None:
            shader.inputs["Emission Color"].default_value = (*emission, 1.0)
            shader.inputs["Emission Strength"].default_value = 1.25
    return mat

def accessory(name, dimensions, location, material, bevel=0.035):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location)
    obj = bpy.context.object
    obj.name = f"{CONTACT_ID.upper()}_{name}"
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    if bevel > 0:
        mod = obj.modifiers.new("Soft tailored edges", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        obj.modifiers.new("Weighted corner normals", "WEIGHTED_NORMAL")
    obj.parent = rig
    return obj

def sphere_detail(name, location, scale, material):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, location=location)
    obj = bpy.context.object
    obj.name = f"{CONTACT_ID.upper()}_{name}"
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    for face in obj.data.polygons:
        face.use_smooth = True
    obj.parent = rig
    return obj

if CONTACT_ID == "maya":
    recolor("Jacket | graphite technical fabric", (0.19, 0.105, 0.045), 0.08, 0.82)
    recolor("Jacket | muted teal panels", (0.76, 0.36, 0.10), 0.12, 0.55)
    recolor("Skin | warm neutral", (0.36, 0.20, 0.12), roughness=0.86)
    recolor("Hair | deep brown", (0.055, 0.025, 0.012))
    apron = recolor("Maya apron leather", (0.12, 0.075, 0.045), roughness=0.9)
    trim = recolor("Maya apron trim", (0.92, 0.57, 0.20), metallic=0.22, roughness=0.45)
    accessory("MarketApron", (0.43, 0.075, 0.58), (0.0, -0.17, 1.12), apron, 0.025)
    accessory("ApronTopBand", (0.44, 0.08, 0.07), (0.0, -0.215, 1.43), trim, 0.012)
    accessory("ApronPocket", (0.22, 0.045, 0.17), (0.10, -0.22, 1.02), trim, 0.012)
    accessory("MarketDataSlate", (0.13, 0.035, 0.21), (0.29, -0.12, 1.02), trim, 0.015)
    sphere_detail("HairTie", (0.0, 0.055, 2.05), (0.105, 0.10, 0.12), recolor("HairTie material", (0.78, 0.32, 0.08)))
elif CONTACT_ID == "dr_icaro":
    recolor("Jacket | graphite technical fabric", (0.76, 0.84, 0.79), 0.0, 0.92)
    recolor("Jacket | muted teal panels", (0.10, 0.42, 0.34), 0.08, 0.58)
    recolor("Skin | warm neutral", (0.61, 0.41, 0.29), roughness=0.86)
    recolor("Hair | deep brown", (0.42, 0.45, 0.47))
    coat = recolor("Icaro coat panels", (0.88, 0.93, 0.88), roughness=0.88)
    teal = recolor("Icaro medical trim", (0.06, 0.48, 0.36), metallic=0.12, roughness=0.5, emission=(0.02, 0.13, 0.09))
    badge = recolor("Icaro medical badge", (0.04, 0.22, 0.19), metallic=0.2, roughness=0.4)
    accessory("ClinicCoatFrontLeft", (0.16, 0.055, 0.55), (-0.13, -0.17, 1.24), coat, 0.02)
    accessory("ClinicCoatFrontRight", (0.16, 0.055, 0.55), (0.13, -0.17, 1.24), coat, 0.02)
    accessory("ClinicCollarLeft", (0.13, 0.07, 0.16), (-0.08, -0.20, 1.54), teal, 0.012)
    accessory("ClinicCollarRight", (0.13, 0.07, 0.16), (0.08, -0.20, 1.54), teal, 0.012)
    accessory("MedicalBadge", (0.12, 0.035, 0.14), (0.20, -0.22, 1.43), badge, 0.012)
    accessory("MedicalCrossHorizontal", (0.085, 0.02, 0.025), (0.20, -0.245, 1.43), coat, 0.006)
    accessory("MedicalCrossVertical", (0.025, 0.02, 0.085), (0.20, -0.245, 1.43), coat, 0.006)
elif CONTACT_ID == "razor":
    recolor("Jacket | graphite technical fabric", (0.055, 0.025, 0.075), 0.2, 0.48)
    recolor("Jacket | muted teal panels", (0.42, 0.055, 0.23), 0.26, 0.38, emission=(0.20, 0.015, 0.09))
    recolor("Skin | warm neutral", (0.34, 0.22, 0.18), roughness=0.84)
    recolor("Hair | deep brown", (0.035, 0.018, 0.055))
    armor = recolor("Razor armor", (0.10, 0.045, 0.14), metallic=0.58, roughness=0.34)
    neon = recolor("Razor faction accent", (0.92, 0.12, 0.48), metallic=0.18, roughness=0.3, emission=(0.62, 0.025, 0.24))
    accessory("ShoulderArmorLeft", (0.34, 0.20, 0.27), (-0.31, -0.02, 1.54), armor, 0.045)
    accessory("ChestHarness", (0.10, 0.06, 0.62), (0.08, -0.18, 1.19), neon, 0.018)
    accessory("FactionMark", (0.13, 0.035, 0.13), (0.22, -0.22, 1.43), neon, 0.012)
    accessory("BeltUtilityPlate", (0.22, 0.08, 0.12), (-0.17, -0.15, 0.91), armor, 0.02)
    sphere_detail("Mohawk", (0.0, 0.015, 2.12), (0.055, 0.09, 0.19), neon)

# Export only the character rig and its skinned meshes.
bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
for obj in bpy.context.scene.objects:
    if obj.type == "MESH":
        obj.select_set(True)
bpy.context.view_layer.objects.active = rig
OUT.parent.mkdir(parents=True, exist_ok=True)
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
data = OUT.read_bytes()
if data[:4] != b"glTF" or len(data) < 12000:
    raise RuntimeError(f"Invalid contact GLB: {OUT} ({len(data)} bytes)")
print(f"CONTACT_GLB_CREATED id={CONTACT_ID} path={OUT} bytes={len(data)}")
