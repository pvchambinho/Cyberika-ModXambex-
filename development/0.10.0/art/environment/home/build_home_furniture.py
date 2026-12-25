import bpy
import math
from mathutils import Vector, Matrix

# Original, modular furniture set for the Lagoa da Porta residence.
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

def material(name, color, metallic=0.0, roughness=0.72):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat

wood = material("Warm walnut", (0.22, 0.105, 0.055))
wood_light = material("Honey wood", (0.43, 0.24, 0.12))
fabric = material("Deep teal upholstery", (0.035, 0.19, 0.22))
fabric_light = material("Cushion blue", (0.08, 0.31, 0.36))
metal = material("Brushed dark metal", (0.075, 0.095, 0.12), 0.78, 0.32)
black = material("Black glass", (0.012, 0.02, 0.028), 0.35, 0.2)
ceramic = material("Warm white ceramic", (0.76, 0.79, 0.78), 0.05, 0.28)
tile = material("Bathroom pale stone", (0.42, 0.49, 0.5), 0.05, 0.5)
steel = material("Kitchen stainless steel", (0.34, 0.4, 0.43), 0.8, 0.25)
green = material("Indoor plant leaves", (0.06, 0.24, 0.13))
soil = material("Plant pot terracotta", (0.36, 0.12, 0.075))

def cube(name, loc, dims, mat, bevel=0.035):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    if bevel:
        mod = obj.modifiers.new("Soft manufactured edges", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        obj.modifiers.new("Weighted corner normals", "WEIGHTED_NORMAL")
    return obj

def cyl(name, loc, radius, depth, mat, vertices=20):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(mat)
    bevel = obj.modifiers.new("Edge bevel", "BEVEL")
    bevel.width = 0.025
    bevel.segments = 2
    obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    return obj

# SALA: sofa, cushions, low table, media cabinet and a floor lamp.
cube("Living sofa base", (-6.0, 0.42, -3.4), (2.55, 0.48, 1.05), fabric)
cube("Living sofa back", (-6.0, 0.92, -2.95), (2.55, 0.82, 0.22), fabric)
for x in (-6.85, -5.15):
    cube("Sofa arm", (x, 0.72, -3.4), (0.22, 0.68, 1.0), fabric_light)
for x in (-6.65, -5.85, -5.05):
    cube("Sofa seat cushion", (x, 0.7, -3.48), (0.72, 0.16, 0.78), fabric_light, 0.06)
# Two soft back cushions and restrained piping finish the living-room seating.
sofa_piping = material("Sofa cushion piping", (0.58, 0.43, 0.27), 0.0, 0.88)
for x in (-6.58, -5.42):
    cube("Sofa back cushion", (x, 0.88, -2.79), (0.82, 0.56, 0.16), fabric_light, 0.075)
    cube("Sofa cushion piping", (x, 0.88, -2.704), (0.70, 0.018, 0.012), sofa_piping, 0.006)
cube("Coffee table top", (-3.9, 0.55, -3.5), (1.5, 0.12, 0.9), wood_light)
for x in (-4.5, -3.3):
    for z in (-3.85, -3.15):
        cube("Coffee table leg", (x, 0.28, z), (0.07, 0.52, 0.07), metal, 0.015)
cube("Media cabinet", (-8.15, 0.52, -3.45), (0.48, 0.95, 2.0), wood)
cube("Television screen", (-7.87, 1.45, -3.45), (0.09, 1.05, 1.65), black, 0.025)
cyl("Floor lamp base", (-3.1, 0.12, -5.8), 0.24, 0.18, metal)
cyl("Floor lamp stem", (-3.1, 1.05, -5.8), 0.035, 1.8, metal, 12)
cyl("Floor lamp shade", (-3.1, 1.95, -5.8), 0.25, 0.32, ceramic)

# BEDROOM: bed frame, mattress, pillows, bedside tables and wardrobe.
cube("Bedroom bed frame", (-5.55, 0.32, 2.8), (3.0, 0.42, 2.35), wood)
cube("Bedroom mattress", (-5.55, 0.62, 2.8), (2.82, 0.28, 2.2), ceramic, 0.11)
cube("Bed blanket", (-5.55, 0.79, 3.35), (2.78, 0.12, 1.05), fabric, 0.07)
for x in (-6.25, -4.85):
    cube("Bed pillow", (x, 0.84, 1.95), (0.62, 0.16, 0.48), fabric_light, 0.08)
for x in (-7.5, -3.6):
    cube("Bedside table", (x, 0.48, 1.95), (0.72, 0.88, 0.7), wood_light)
    cube("Bedside drawer", (x, 0.62, 1.58), (0.58, 0.16, 0.035), metal, 0.01)
cube("Bedroom wardrobe", (-8.0, 1.25, 5.45), (1.25, 2.5, 2.5), wood)
for z in (4.85, 5.95):
    cube("Wardrobe door panel", (-7.34, 1.28, z), (0.05, 2.18, 1.02), wood_light, 0.02)
    cyl("Wardrobe handle", (-7.27, 1.3, z), 0.035, 0.12, metal, 12)

# KITCHEN: continuous counter, sink, faucet, hob, oven, fridge and dining set.
cube("Kitchen counter base", (6.9, 0.52, -4.65), (2.7, 1.0, 0.72), wood)
cube("Kitchen countertop", (6.9, 1.08, -4.65), (2.82, 0.14, 0.82), steel)
cube("Kitchen backsplash", (6.9, 1.72, -5.0), (2.72, 0.9, 0.08), tile)
cube("Sink basin", (6.3, 1.17, -4.62), (0.72, 0.08, 0.48), black, 0.08)
cyl("Sink faucet stem", (6.3, 1.42, -4.91), 0.035, 0.48, steel, 12)
cube("Cooktop", (7.45, 1.18, -4.6), (0.78, 0.07, 0.58), black)
for x in (7.2, 7.68):
    for z in (-4.78, -4.42):
        cyl("Cooktop burner", (x, 1.23, z), 0.13, 0.035, metal)
cube("Oven front", (7.45, 0.58, -4.25), (0.78, 0.62, 0.05), black)
cube("Fridge body", (4.45, 1.25, -5.0), (1.0, 2.5, 1.15), ceramic)
cube("Fridge freezer door", (4.45, 1.88, -4.4), (0.9, 1.15, 0.045), steel, 0.025)
cube("Fridge lower door", (4.45, 0.78, -4.4), (0.9, 0.95, 0.045), steel, 0.025)
cyl("Fridge handle upper", (4.08, 1.86, -4.36), 0.025, 0.42, metal, 12)
cyl("Fridge handle lower", (4.08, 0.8, -4.36), 0.025, 0.35, metal, 12)
cube("Dining table top", (4.3, 0.85, -1.65), (2.0, 0.14, 1.1), wood_light)
for x in (3.55, 5.05):
    for z in (-2.0, -1.3):
        cube("Dining table leg", (x, 0.42, z), (0.09, 0.82, 0.09), metal, 0.02)
for x in (3.55, 5.05):
    cube("Dining chair seat", (x, 0.5, -0.55), (0.68, 0.14, 0.65), wood)
    cube("Dining chair back", (x, 0.95, -0.25), (0.68, 0.95, 0.12), wood_light)
    for dx in (-0.25, 0.25):
        for dz in (-0.23, 0.23):
            cube("Dining chair leg", (x+dx, 0.24, -0.55+dz), (0.055, 0.5, 0.055), metal, 0.01)

# Kitchen joinery finish: distinct cabinet fronts, pulls and oven controls.
kitchen_front = material("Kitchen cabinet front warm oak", (0.32, 0.17, 0.085), 0.0, 0.58)
kitchen_reveal = material("Kitchen cabinet shadow reveal", (0.075, 0.06, 0.05), 0.0, 0.78)
for x in (6.02, 6.9, 7.78):
    cube("Kitchen lower cabinet inset", (x, 0.52, -4.272), (0.82, 0.78, 0.035), kitchen_front, 0.025)
    cube("Kitchen cabinet reveal", (x, 0.52, -4.292), (0.72, 0.68, 0.012), kitchen_reveal, 0.012)
    cube("Kitchen cabinet center panel", (x, 0.52, -4.301), (0.66, 0.62, 0.012), kitchen_front, 0.012)
    cube("Kitchen cabinet pull", (x, 0.78, -4.34), (0.22, 0.035, 0.045), steel, 0.015)
for x in (7.18, 7.45, 7.72):
    cyl("Oven control dial", (x, 0.82, -4.205), 0.065, 0.045, steel, 20)
    cube("Oven dial index", (x, 0.82, -4.178), (0.012, 0.045, 0.012), ceramic, 0.003)
# A small drain and overflow make the sink read clearly at close range.
cyl("Kitchen sink drain ring", (6.3, 1.218, -4.62), 0.075, 0.012, steel, 20)
cyl("Kitchen sink drain center", (6.3, 1.227, -4.62), 0.038, 0.012, black, 20)

# BATHROOM: shower tray and screen, toilet, vanity and mirror.
cube("Shower tray", (7.1, 0.16, 4.9), (2.0, 0.24, 2.3), ceramic, 0.08)
cube("Shower back panel", (7.1, 1.4, 6.0), (2.0, 2.5, 0.08), tile)
cube("Shower glass screen", (6.0, 1.35, 4.9), (0.06, 2.3, 2.15), ceramic, 0.015)
cyl("Shower pipe", (7.75, 1.75, 5.75), 0.035, 1.6, steel, 12)
cyl("Shower head", (7.75, 2.55, 5.75), 0.16, 0.08, steel)
cube("Toilet cistern", (4.35, 0.75, 5.45), (0.72, 1.1, 0.32), ceramic, 0.08)
cyl("Toilet bowl", (4.35, 0.38, 4.95), 0.42, 0.32, ceramic, 24)
cube("Bathroom vanity", (4.4, 0.62, 2.5), (1.5, 1.15, 0.7), wood)
cube("Bathroom sink", (4.4, 1.25, 2.5), (1.25, 0.12, 0.55), ceramic, 0.12)
cube("Bathroom mirror", (4.4, 1.9, 2.1), (1.3, 1.05, 0.07), black, 0.025)

# PERSONAL TECH: a compact slate and a cup on the living-room coffee table.
# These props reinforce the lived-in cyberpunk setting without adding gameplay
# dependencies or changing furniture placement and collision.
slate_frame = material("Personal slate graphite", (0.025, 0.045, 0.06), 0.58, 0.24)
slate_glass = material("Personal slate display", (0.025, 0.16, 0.2), 0.32, 0.2)
slate_glass.use_nodes = True
slate_bsdf = slate_glass.node_tree.nodes.get("Principled BSDF")
slate_bsdf.inputs["Emission Color"].default_value = (0.015, 0.16, 0.22, 1.0)
slate_bsdf.inputs["Emission Strength"].default_value = 0.65
cup_mat = material("Ceramic coffee cup", (0.72, 0.68, 0.58), 0.0, 0.28)
coffee_mat = material("Coffee surface", (0.095, 0.045, 0.025), 0.0, 0.22)

cube("Living personal data slate", (-4.12, 0.66, -3.42), (0.52, 0.035, 0.34), slate_frame, 0.025)
cube("Living personal data slate screen", (-4.12, 0.681, -3.42), (0.46, 0.009, 0.28), slate_glass, 0.012)
cyl("Living coffee cup", (-3.48, 0.72, -3.55), 0.105, 0.18, cup_mat, 20)
cyl("Living coffee surface", (-3.48, 0.815, -3.55), 0.082, 0.012, coffee_mat, 20)
cyl("Living cup saucer", (-3.48, 0.645, -3.55), 0.15, 0.025, ceramic, 24)

# Decorative plant in the living room, made of simple but modeled geometry.
cyl("Plant pot", (-3.2, 0.32, -1.1), 0.25, 0.55, soil)
for i in range(7):
    angle = i * math.tau / 7.0
    loc = (-3.2 + math.cos(angle)*0.18, 0.95 + (i%3)*0.12, -1.1 + math.sin(angle)*0.18)
    leaf = cube("Plant leaf", loc, (0.14, 0.85, 0.2), green, 0.04)
    leaf.rotation_euler[2] = angle

# LOCAL CHARACTER: lived-in details for a modest Lagoa da Porta home.
# A woven floor runner and textile-inspired wall panel add warmth without
# turning the residence into a generic neon apartment.
rug_base = material("Woven cotton rug", (0.34, 0.19, 0.12))
rug_light = material("Rug natural thread", (0.72, 0.52, 0.31))
rug_dark = material("Rug indigo thread", (0.08, 0.18, 0.25))
frame_mat = material("Dark timber picture frame", (0.12, 0.075, 0.045))
art_clay = material("Textile art terracotta", (0.62, 0.22, 0.12))
art_gold = material("Textile art ochre", (0.82, 0.57, 0.22))
art_blue = material("Textile art indigo", (0.10, 0.24, 0.32))

cube("Living woven rug", (-4.65, 0.045, -3.55), (3.35, 0.07, 2.25), rug_base, 0.025)
for index in range(7):
    x = -6.1 + index * 0.48
    cube("Rug woven stripe", (x, 0.086, -3.55), (0.055, 0.012, 2.05), rug_light if index % 2 == 0 else rug_dark, 0.004)
for z in (-4.48, -2.62):
    cube("Rug border stitch", (-4.65, 0.087, z), (3.12, 0.012, 0.045), rug_light, 0.004)

# Framed geometric textile composition on the living-room wall.
cube("Living textile picture frame", (-5.35, 2.0, -6.82), (1.9, 1.25, 0.09), frame_mat, 0.025)
cube("Living textile picture canvas", (-5.35, 2.0, -6.765), (1.72, 1.07, 0.025), ceramic, 0.005)
cube("Textile art terracotta panel", (-5.78, 2.0, -6.742), (0.46, 0.82, 0.025), art_clay, 0.004)
cube("Textile art ochre panel", (-5.28, 2.0, -6.742), (0.42, 0.82, 0.025), art_gold, 0.004)
cube("Textile art indigo panel", (-4.82, 2.0, -6.742), (0.36, 0.82, 0.025), art_blue, 0.004)
for z in (1.78, 2.0, 2.22):
    cube("Textile art cross weave", (-5.35, z, -6.72), (1.55, 0.035, 0.018), rug_light, 0.003)

# Everyday bedside objects: a warm lamp and a small stack of books.
book_red = material("Book cover muted red", (0.42, 0.12, 0.09))
book_green = material("Book cover muted green", (0.12, 0.25, 0.18))
for x, mat in ((-7.5, book_red), (-7.5, book_green)):
    cube("Bedside book", (x, 0.98, 1.95), (0.38, 0.07, 0.28), mat, 0.012)
cyl("Bedside lamp base", (-3.6, 0.98, 1.95), 0.13, 0.08, metal)

# Bedroom routine details: a ventilated laundry hamper and house slippers.
# These props stay clear of the bed, wardrobe doors and existing interaction areas.
hamper_mat = material("Laundry hamper woven charcoal", (0.12, 0.16, 0.17), 0.08, 0.88)
hamper_linen = material("Laundry hamper linen", (0.58, 0.54, 0.46), 0.0, 0.9)
cube("Bedroom laundry hamper body", (-7.05, 0.48, 3.65), (0.72, 0.82, 0.72), hamper_mat, 0.07)
cube("Bedroom laundry hamper rim", (-7.05, 0.91, 3.65), (0.78, 0.08, 0.78), wood_light, 0.035)
for side in range(4):
    for band in range(4):
        if side == 0:
            loc = (-7.05, 0.36 + band * 0.16, 3.275)
            dims = (0.52, 0.035, 0.018)
        elif side == 1:
            loc = (-7.05, 0.36 + band * 0.16, 4.025)
            dims = (0.52, 0.035, 0.018)
        elif side == 2:
            loc = (-7.425, 0.36 + band * 0.16, 3.65)
            dims = (0.018, 0.035, 0.52)
        else:
            loc = (-6.675, 0.36 + band * 0.16, 3.65)
            dims = (0.018, 0.035, 0.52)
        cube("Bedroom hamper ventilation weave", loc, dims, hamper_linen, 0.008)
slipper_mat = material("House slippers muted blue", (0.08, 0.22, 0.28), 0.0, 0.82)
for x in (-5.95, -5.25):
    cube("Bedroom house slipper sole", (x, 0.10, 4.22), (0.30, 0.08, 0.58), metal, 0.045)
    cube("Bedroom house slipper upper", (x, 0.17, 4.22), (0.28, 0.11, 0.34), slipper_mat, 0.06)
cyl("Bedside lamp stem", (-3.6, 1.16, 1.95), 0.025, 0.32, metal, 12)
cyl("Bedside lamp shade", (-3.6, 1.38, 1.95), 0.16, 0.22, ceramic, 16)

# Bedroom floor textile: a compact woven runner at the foot of the bed.
# It adds a quiet domestic detail while staying outside the furniture footprint.
bedroom_rug = material("Bedroom runner warm cotton", (0.28, 0.17, 0.12), 0.0, 0.94)
bedroom_rug_light = material("Bedroom runner woven thread", (0.68, 0.49, 0.30), 0.0, 0.92)
bedroom_rug_dark = material("Bedroom runner indigo thread", (0.09, 0.19, 0.25), 0.0, 0.9)
cube("Bedroom woven runner", (-5.55, 0.055, 4.92), (2.35, 0.06, 0.72), bedroom_rug, 0.025)
for index in range(9):
    x = -6.55 + index * 0.25
    cube("Bedroom runner woven stripe", (x, 0.09, 4.92), (0.035, 0.012, 0.62), bedroom_rug_light if index % 2 == 0 else bedroom_rug_dark, 0.003)
for z in (4.59, 5.25):
    cube("Bedroom runner border stitch", (-5.55, 0.091, z), (2.18, 0.012, 0.025), bedroom_rug_light, 0.003)

# Small kitchen storage jars and a fruit bowl on the dining surface.
jar_glass = material("Kitchen jar glass", (0.38, 0.55, 0.58), 0.18, 0.22)
jar_lid = material("Kitchen jar lids", (0.24, 0.27, 0.28), 0.65, 0.3)
fruit = material("Fruit muted citrus", (0.76, 0.39, 0.08))
for x in (6.0, 6.48, 6.96):
    cyl("Kitchen pantry jar", (x, 1.25, -4.85), 0.12, 0.34, jar_glass, 16)
    cyl("Kitchen pantry jar lid", (x, 1.44, -4.85), 0.13, 0.055, jar_lid, 16)
cyl("Dining fruit bowl", (4.3, 0.98, -1.65), 0.34, 0.12, ceramic, 24)
for x, z in ((4.16, -1.62), (4.38, -1.7), (4.3, -1.48)):
    cyl("Dining fruit", (x, 1.09, z), 0.075, 0.13, fruit, 12)

# Folded towel and a simple wall rail make the bathroom feel occupied.
towel = material("Bathroom cotton towel", (0.72, 0.78, 0.76))
cyl("Bathroom towel rail", (5.35, 1.75, 2.02), 0.035, 1.15, steel, 12)
cube("Bathroom hanging towel", (5.35, 1.48, 2.02), (0.62, 0.52, 0.07), towel, 0.025)
for y in (1.32, 1.4):
    cube("Bathroom towel hem", (5.35, y, 1.98), (0.58, 0.025, 0.012), tile, 0.003)

# Bathroom finishing details: framed mirror, tap, controls and daily-use toiletries.
mirror_frame = material("Bathroom mirror dark walnut frame", (0.12, 0.075, 0.045), 0.35, 0.42)
mirror_edge = material("Bathroom mirror bevel", (0.48, 0.58, 0.61), 0.72, 0.18)
chrome = material("Bathroom polished chrome", (0.58, 0.66, 0.69), 0.88, 0.2)
soap = material("Bathroom soap bottle sea glass", (0.12, 0.34, 0.36), 0.12, 0.3)
cube("Bathroom mirror top frame", (4.4, 2.45, 2.1), (1.42, 0.09, 0.09), mirror_frame, 0.025)
cube("Bathroom mirror bottom frame", (4.4, 1.35, 2.1), (1.42, 0.09, 0.09), mirror_frame, 0.025)
for x in (3.77, 5.03):
    cube("Bathroom mirror side frame", (x, 1.9, 2.1), (0.09, 1.0, 0.09), mirror_frame, 0.025)
# Compact mixer tap and two tactile controls sit on the vanity basin.
cyl("Bathroom faucet base", (4.4, 1.34, 2.83), 0.09, 0.07, chrome, 16)
cyl("Bathroom faucet stem", (4.4, 1.48, 2.83), 0.035, 0.24, chrome, 12)
cube("Bathroom faucet spout", (4.4, 1.58, 2.98), (0.28, 0.055, 0.055), chrome, 0.025)
for x in (4.12, 4.68):
    cyl("Bathroom mixer control", (x, 1.34, 2.83), 0.055, 0.06, chrome, 16)
cyl("Bathroom soap dispenser", (3.92, 1.39, 2.52), 0.085, 0.28, soap, 20)
cyl("Bathroom soap pump", (3.92, 1.55, 2.52), 0.025, 0.08, chrome, 12)
cube("Bathroom soap pump nozzle", (3.99, 1.59, 2.52), (0.12, 0.025, 0.035), chrome, 0.01)
# A small wall hook and folded hand cloth complete the wash area.
cyl("Bathroom hand towel hook", (5.9, 1.82, 2.55), 0.045, 0.12, chrome, 12)

# Furniture dimensions above are authored in the game's Y-up convention.
# Convert the whole scene to Blender Z-up before glTF's standard Y-up export conversion.
axis_to_blender_z_up = Matrix.Rotation(math.radians(90.0), 4, "X")
for obj in bpy.context.scene.objects:
    obj.matrix_world = axis_to_blender_z_up @ obj.matrix_world

# Apply modifiers and export a single organized GLB, preserving individual mesh objects.
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath="development/0.10.0/art/environment/home/home_furniture.glb",
                          export_format="GLB", use_selection=True,
                          export_apply=True, export_materials="EXPORT",
                          export_cameras=False, export_lights=False)
print("TOBIAS_HOME_FURNITURE_EXPORTED")
