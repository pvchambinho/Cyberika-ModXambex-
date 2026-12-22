import bpy
import math
import os
from mathutils import Vector
from pathlib import Path

# Tobias City — original stylized-realistic street protagonist.
# Source-of-truth Blender build; generated GLB is committed by the CI workflow.\n# Exporter dependencies are provisioned by build-player-model.yml; pushes rebase onto the current branch head with bounded retries.
# All geometry, materials, rig and motion clips are generated from this source.

OUT = Path(os.environ.get("TOBIAS_PLAYER_GLB", bpy.path.abspath("//player.glb")) )
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.materials, bpy.data.armatures, bpy.data.actions):
    for block in list(datablocks):
        if block.users == 0:
            datablocks.remove(block)

def material(name, color, metallic=0.0, roughness=0.72):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1.0)
    m.use_nodes = True
    bs = m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = (*color, 1.0)
    bs.inputs["Metallic"].default_value = metallic
    bs.inputs["Roughness"].default_value = roughness
    return m

JACKET = material("Jacket | graphite technical fabric", (0.055, 0.075, 0.095), 0.12)
PANEL = material("Jacket | muted teal panels", (0.035, 0.22, 0.25), 0.18)
PANTS = material("Trousers | dark woven textile", (0.075, 0.085, 0.105), 0.02)
SKIN = material("Skin | warm neutral", (0.48, 0.29, 0.21), 0.0, 0.82)
BOOT = material("Boots | reinforced black leather", (0.025, 0.03, 0.038), 0.15)
METAL = material("Hardware | brushed alloy", (0.22, 0.28, 0.31), 0.72, 0.3)
GLOW = material("Tech | cyan emissive", (0.02, 0.65, 0.82), 0.25, 0.25)
HAIR = material("Hair | deep brown", (0.045, 0.027, 0.022), 0.0)
EYE = material("Eyes | dark", (0.018, 0.014, 0.012), 0.0, 0.3)

def mesh_object(name, verts, faces, mat, smooth=True):
    mesh = bpy.data.meshes.new(name + "Mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(mat)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if smooth:
        for poly in mesh.polygons:
            poly.use_smooth = True
    return obj

def ring_body(name, profiles, mat, sides=16):
    # Profiles: (height, center_x, center_z, radius_x, radius_z)
    verts, faces = [], []
    for y, cx, cz, rx, rz in profiles:
        for i in range(sides):
            a = 2.0 * math.pi * i / sides
            verts.append((cx + math.cos(a) * rx, cz + math.sin(a) * rz, y))
    for r in range(len(profiles) - 1):
        for i in range(sides):
            a = r * sides + i
            b = r * sides + (i + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    faces.append(tuple(range(sides - 1, -1, -1)))
    base = (len(profiles) - 1) * sides
    faces.append(tuple(base + i for i in range(sides)))
    return mesh_object(name, verts, faces, mat)

def segment(name, a, b, radius_a, radius_b, mat, sides=12):
    a, b = Vector((a[0], a[2], a[1])), Vector((b[0], b[2], b[1]))
    axis = (b - a).normalized()
    u = axis.cross(Vector((0, 0, 1)))
    if u.length < 0.01:
        u = axis.cross(Vector((0, 1, 0)))
    u.normalize()
    v = axis.cross(u).normalized()
    verts, faces = [], []
    for t, radius in ((0.0, radius_a), (0.18, radius_a * 1.03), (0.82, radius_b * 1.03), (1.0, radius_b)):
        center = a.lerp(b, t)
        for i in range(sides):
            angle = 2 * math.pi * i / sides
            p = center + u * (math.cos(angle) * radius) + v * (math.sin(angle) * radius * 0.78)
            verts.append(tuple(p))
    for r in range(3):
        for i in range(sides):
            x = r * sides + i
            y = r * sides + (i + 1) % sides
            faces.append((x, y, y + sides, x + sides))
    return mesh_object(name, verts, faces, mat)

# Clothing silhouette: layered jacket, shaped trousers, neck and head.
torso = ring_body("Jacket | tailored torso", [
    (0.92, 0, 0, 0.19, 0.12), (1.02, 0, 0, 0.235, 0.135),
    (1.22, 0, 0, 0.245, 0.145), (1.43, 0, 0, 0.30, 0.15),
    (1.57, 0, 0, 0.31, 0.14), (1.64, 0, 0, 0.24, 0.12)
], JACKET, 20)
pants = ring_body("Trousers | waist and hips", [
    (0.72, 0, 0, 0.22, 0.13), (0.82, 0, 0, 0.24, 0.14),
    (0.94, 0, 0, 0.22, 0.13), (1.0, 0, 0, 0.21, 0.12)
], PANTS, 18)
segment("Left trouser leg", (-0.13, 0.83, 0), (-0.15, 0.16, 0), 0.105, 0.075, PANTS)
segment("Right trouser leg", (0.13, 0.83, 0), (0.15, 0.16, 0), 0.105, 0.075, PANTS)
segment("Left boot", (-0.15, 0.19, 0.015), (-0.15, 0.055, 0.10), 0.09, 0.11, BOOT)
segment("Right boot", (0.15, 0.19, 0.015), (0.15, 0.055, 0.10), 0.09, 0.11, BOOT)
segment("Neck", (0, 1.58, 0), (0, 1.78, 0), 0.075, 0.07, SKIN)

# Head is an intentionally shaped mesh, not a primitive capsule.
head = ring_body("Head | sculpted silhouette", [
    (1.75, 0, 0, 0.055, 0.07), (1.80, 0, 0, 0.095, 0.09),
    (1.91, 0, 0, 0.115, 0.105), (2.04, 0, 0, 0.105, 0.10),
    (2.10, 0, 0, 0.07, 0.075)
], SKIN, 20)
segment("Hair crown", (0, 2.06, 0), (0, 2.13, 0), 0.11, 0.075, HAIR, 16)

# Face details: brows, eyes, ears and mouth oriented toward -Z.
for side, suffix in ((-1, "L"), (1, "R")):
    segment("Eye " + suffix, (side * 0.045, 1.955, -0.091), (side * 0.045, 1.955, -0.105), 0.012, 0.012, EYE, 8)
    segment("Brow " + suffix, (side * 0.025, 1.982, -0.095), (side * 0.068, 1.978, -0.087), 0.009, 0.007, HAIR, 8)
    segment("Ear " + suffix, (side * 0.105, 1.91, -0.005), (side * 0.125, 1.91, -0.025), 0.027, 0.022, SKIN, 8)
segment("Nose", (0, 1.94, -0.09), (0, 1.91, -0.125), 0.018, 0.01, SKIN, 8)
segment("Mouth", (-0.025, 1.875, -0.096), (0.025, 1.875, -0.096), 0.006, 0.006, HAIR, 8)

# Layered hairline and short side locks add a readable head silhouette.
segment("Hair fringe", (-0.075, 2.035, -0.065), (0.055, 2.025, -0.085), 0.035, 0.028, HAIR, 10)
for side in (-1, 1):
    segment("Hair side lock", (side * 0.092, 2.025, -0.005), (side * 0.105, 1.925, -0.015), 0.035, 0.022, HAIR, 10)

# Sleeves, forearms and articulated gloves.
for side, suffix in ((-1, "L"), (1, "R")):
    shoulder = (side * 0.28, 1.53, 0)
    elbow = (side * 0.39, 1.19, -0.005)
    wrist = (side * 0.43, 0.91, -0.015)
    segment("Jacket sleeve " + suffix, shoulder, elbow, 0.105, 0.085, JACKET)
    segment("Forearm " + suffix, elbow, wrist, 0.08, 0.06, PANEL)
    segment("Glove " + suffix, wrist, (side * 0.44, 0.82, -0.02), 0.06, 0.055, BOOT)
    # Shoulder reinforcement and forearm tech strip.
    segment("Shoulder guard " + suffix, (side * 0.27, 1.57, 0), (side * 0.39, 1.49, 0), 0.095, 0.07, PANEL)
    segment("Wrist hardware " + suffix, (side * 0.43, 0.94, -0.015), (side * 0.435, 0.91, -0.015), 0.068, 0.068, METAL)

# Jacket front panels, structured collar, seams, utility pouch and tech markers.
segment("Jacket zipper", (0, 1.02, -0.14), (0, 1.55, -0.14), 0.009, 0.009, METAL, 8)
segment("Collar left", (-0.105, 1.61, -0.105), (0, 1.53, -0.155), 0.035, 0.028, PANEL, 10)
segment("Collar right", (0.105, 1.61, -0.105), (0, 1.53, -0.155), 0.035, 0.028, PANEL, 10)
segment("Left jacket seam", (-0.205, 1.12, -0.105), (-0.235, 1.43, -0.105), 0.006, 0.006, PANEL, 6)
segment("Right jacket seam", (0.205, 1.12, -0.105), (0.235, 1.43, -0.105), 0.006, 0.006, PANEL, 6)
segment("Chest tech strip", (-0.19, 1.45, -0.132), (-0.12, 1.45, -0.14), 0.018, 0.018, GLOW, 8)
segment("Utility belt", (-0.20, 0.91, -0.01), (0.20, 0.91, -0.01), 0.035, 0.035, METAL, 10)
segment("Utility pouch", (0.14, 0.91, -0.095), (0.23, 0.91, -0.095), 0.055, 0.045, BOOT, 8)
segment("Pouch clasp", (0.18, 0.91, -0.14), (0.20, 0.91, -0.14), 0.012, 0.012, METAL, 8)

# Reinforced boot soles and ankle cuffs improve the lower-body read.
for side in (-1, 1):
    segment("Boot sole", (side * 0.15, 0.075, 0.105), (side * 0.15, 0.075, -0.015), 0.105, 0.105, METAL, 10)
    segment("Boot ankle cuff", (side * 0.15, 0.19, 0.0), (side * 0.15, 0.22, 0.0), 0.083, 0.083, PANEL, 10)

# Rig bones in Blender Z-up coordinates; the model is exported Y-up by glTF.
arm_data = bpy.data.armatures.new("TobiasCityHumanoidRig")
rig = bpy.data.objects.new("TobiasCity_PlayerRig", arm_data)
bpy.context.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
rig.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
bones = {
    "root": ((0, 0, 0), (0, 0, 0.88), None),
    "pelvis": ((0, 0, 0.82), (0, 0, 1.02), "root"),
    "spine": ((0, 0, 1.02), (0, 0, 1.36), "pelvis"),
    "chest": ((0, 0, 1.36), (0, 0, 1.59), "spine"),
    "neck": ((0, 0, 1.59), (0, 0, 1.79), "chest"),
    "head": ((0, 0, 1.79), (0, 0, 2.12), "neck"),
}
for side, suffix in ((-1, "L"), (1, "R")):
    bones["upper_arm."+suffix] = ((side*0.28, 0, 1.53), (side*0.39, 0, 1.19), "chest")
    bones["forearm."+suffix] = ((side*0.39, 0, 1.19), (side*0.43, 0, 0.91), "upper_arm."+suffix)
    bones["hand."+suffix] = ((side*0.43, 0, 0.91), (side*0.44, 0, 0.82), "forearm."+suffix)
    bones["thigh."+suffix] = ((side*0.13, 0, 0.86), (side*0.15, 0, 0.48), "pelvis")
    bones["shin."+suffix] = ((side*0.15, 0, 0.48), (side*0.15, 0, 0.14), "thigh."+suffix)
    bones["foot."+suffix] = ((side*0.15, 0, 0.14), (side*0.15, -0.12, 0.07), "shin."+suffix)
for name, (head_pos, tail_pos, parent) in bones.items():
    bone = arm_data.edit_bones.new(name)
    bone.head = head_pos
    bone.tail = tail_pos
    if parent:
        bone.parent = arm_data.edit_bones[parent]
bpy.ops.object.mode_set(mode="OBJECT")

# Smooth proximity weights against bone segments.
def point_segment_distance(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-8)))
    return (p - (a + t * ab)).length

bone_segments = {}
for name, (h, t, _) in bones.items():
    bone_segments[name] = (Vector(h), Vector(t))

for obj in list(bpy.context.scene.objects):
    if obj.type != "MESH":
        continue
    groups = {name: obj.vertex_groups.new(name=name) for name in bones}
    for vertex in obj.data.vertices:
        p = obj.matrix_world @ vertex.co
        distances = sorted((point_segment_distance(p, a, b), name) for name, (a, b) in bone_segments.items())
        nearest = distances[:2]
        weights = [1.0 / max(d, 0.025) ** 3 for d, _ in nearest]
        total = sum(weights)
        for weight, (_, name) in zip(weights, nearest):
            groups[name].add([vertex.index], weight / total, "REPLACE")
    modifier = obj.modifiers.new("Humanoid skin", "ARMATURE")
    modifier.object = rig
    obj.parent = rig

# Keyed animation clips. Conservative motions are designed to read from an isometric camera.
def action_clip(name, frame_keys):
    bpy.context.scene.frame_start = 1
    bpy.context.scene.frame_end = max(frame_keys.keys())
    bpy.ops.object.mode_set(mode="OBJECT") if rig.mode != "OBJECT" else None
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="POSE")
    for pose_bone in rig.pose.bones:
        pose_bone.rotation_mode = "XYZ"
        for frame, rotations in frame_keys.items():
            rot = rotations.get(pose_bone.name, (0, 0, 0))
            pose_bone.rotation_euler = rot
            pose_bone.keyframe_insert(data_path="rotation_euler", frame=frame, group=pose_bone.name)
    bpy.ops.object.mode_set(mode="OBJECT")
    action = rig.animation_data.action
    action.name = name
    action.use_fake_user = True
    return action

idle = {
    1: {}, 16: {"chest": (0.015, 0, 0), "head": (0, 0.012, 0)},
    32: {}, 48: {"chest": (-0.015, 0, 0), "head": (0, -0.012, 0)}, 64: {}
}
walk = {
    1: {"upper_arm.L": (0.32, 0, 0), "upper_arm.R": (-0.32, 0, 0), "thigh.L": (-0.42, 0, 0), "thigh.R": (0.42, 0, 0)},
    9: {"upper_arm.L": (-0.32, 0, 0), "upper_arm.R": (0.32, 0, 0), "thigh.L": (0.42, 0, 0), "thigh.R": (-0.42, 0, 0)},
    17: {"upper_arm.L": (0.32, 0, 0), "upper_arm.R": (-0.32, 0, 0), "thigh.L": (-0.42, 0, 0), "thigh.R": (0.42, 0, 0)}
}
attack = {
    1: {}, 5: {"chest": (-0.18, 0, 0), "upper_arm.R": (-0.9, 0, 0)},
    9: {"chest": (0.16, 0, 0), "upper_arm.R": (0.75, 0, 0), "forearm.R": (-0.45, 0, 0)},
    15: {}
}
run = {
    1: {"upper_arm.L": (0.62, 0, 0), "upper_arm.R": (-0.62, 0, 0), "thigh.L": (-0.72, 0, 0), "thigh.R": (0.72, 0, 0), "chest": (0.06, 0, 0)},
    5: {"upper_arm.L": (-0.62, 0, 0), "upper_arm.R": (0.62, 0, 0), "thigh.L": (0.72, 0, 0), "thigh.R": (-0.72, 0, 0), "chest": (-0.04, 0, 0)},
    9: {"upper_arm.L": (0.62, 0, 0), "upper_arm.R": (-0.62, 0, 0), "thigh.L": (-0.72, 0, 0), "thigh.R": (0.72, 0, 0), "chest": (0.06, 0, 0)}
}
hit = {
    1: {}, 4: {"chest": (-0.22, 0, 0), "head": (0.12, 0, 0)},
    8: {"chest": (0.08, 0, 0), "head": (-0.06, 0, 0)}, 14: {}
}
death = {
    1: {}, 5: {"chest": (0.28, 0, 0), "head": (-0.18, 0, 0)},
    12: {"chest": (0.9, 0, 0), "head": (-0.35, 0, 0)},
    24: {"chest": (1.2, 0, 0), "head": (-0.5, 0, 0)}
}
clips = [("idle", idle), ("walk", walk), ("run", run), ("attack", attack), ("hit", hit), ("death", death)]
for clip_name, keys in clips:
    action_clip(clip_name, keys)
    if rig.animation_data.action:
        track = rig.animation_data.nla_tracks.new()
        track.name = clip_name
        strip = track.strips.new(clip_name, 1, rig.animation_data.action)
        strip.name = clip_name
        rig.animation_data.action = None

# Select rig and mesh only, export glTF binary with embedded materials and animation clips.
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
print("PLAYER_GLB_CREATED", OUT)
