import bpy
import math
import sys
from pathlib import Path

# Debian Blender packages expose system Python modules outside Blender's default path.
SYSTEM_PYTHON_PACKAGES = Path('/usr/lib/python3/dist-packages')
if SYSTEM_PYTHON_PACKAGES.exists():
    sys.path.append(str(SYSTEM_PYTHON_PACKAGES))
try:
    import numpy  # Required by Blender's glTF exporter.
except ImportError:
    # Fallback for older workflow revisions that did not install the dependency.
    import subprocess
    subprocess.run(["sudo", "apt-get", "update"], check=True)
    subprocess.run(["sudo", "apt-get", "install", "-y", "python3-numpy"], check=True)
    sys.path.append(str(SYSTEM_PYTHON_PACKAGES))
    import numpy
print('NUMPY_OK', numpy.__version__)

ROOT = Path(__file__).resolve().parent
OUT = ROOT
# All modules are original, optimized for mobile isometric camera readability. Export uses Blender's glTF add-on and NumPy.

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.materials):
    for block in list(datablocks):
        if block.users == 0:
            datablocks.remove(block)

def mat(name, color, metallic=0.0, roughness=0.7, emission=None):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*color, 1.0)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    if emission:
        shader.inputs["Emission Color"].default_value = (*emission, 1.0)
        shader.inputs["Emission Strength"].default_value = 1.6
    return material

CONCRETE = mat("Facade | weathered blue concrete", (0.075, 0.105, 0.145), 0.08, 0.88)
CONCRETE_LIGHT = mat("Facade | pale mineral plaster", (0.29, 0.31, 0.33), 0.0, 0.92)
METAL = mat("Trim | dark anodized metal", (0.025, 0.04, 0.06), 0.72, 0.32)
STEEL = mat("Hardware | brushed steel", (0.25, 0.31, 0.35), 0.82, 0.28)
GLASS = mat("Windows | smoked teal glass", (0.012, 0.075, 0.105), 0.55, 0.16)
CYAN = mat("Neon | electric cyan", (0.02, 0.62, 0.82), 0.2, 0.25, (0.02, 0.62, 0.82))
MAGENTA = mat("Neon | magenta", (0.78, 0.045, 0.29), 0.18, 0.25, (0.78, 0.045, 0.29))
AMBER = mat("Neon | warm amber", (0.95, 0.38, 0.06), 0.18, 0.28, (0.95, 0.38, 0.06))
SHUTTER = mat("Roller shutters | graphite", (0.055, 0.065, 0.075), 0.58, 0.46)
FABRIC = mat("Canopy | deep teal", (0.025, 0.17, 0.19), 0.0, 0.82)
FOLIAGE = mat("Residential planters | muted green foliage", (0.075, 0.24, 0.13), 0.0, 0.88)

def cube(name, location, dimensions, material, bevel=0.035):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    if bevel > 0:
        mod = obj.modifiers.new("Soft manufactured edges", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        obj.modifiers.new("Weighted corner normals", "WEIGHTED_NORMAL")
    return obj

def cylinder(name, location, radius, depth, material, rotation=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=radius, depth=depth, location=location, rotation=rotation)
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(material)
    bevel = obj.modifiers.new("Edge highlights", "BEVEL")
    bevel.width = 0.025
    bevel.segments = 2
    obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    return obj

def text_mesh(body, location, size, material, name):
    curve = bpy.data.curves.new(name + "Text", "FONT")
    curve.body = body
    curve.size = size
    curve.extrude = 0.006
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    obj.rotation_euler = (math.radians(90), 0, 0)
    curve.materials.append(material)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    obj.select_set(False)
    return bpy.context.object

def window(name, x, z, width, height, front_y, neon=None):
    cube(name + " | glass", (x, front_y - 0.035, z), (width, 0.09, height), GLASS, 0.025)
    frame = 0.10
    cube(name + " | frame left", (x - width/2, front_y - 0.10, z), (frame, 0.13, height + 0.18), STEEL, 0.02)
    cube(name + " | frame right", (x + width/2, front_y - 0.10, z), (frame, 0.13, height + 0.18), STEEL, 0.02)
    cube(name + " | lintel", (x, front_y - 0.10, z + height/2), (width + 0.18, 0.13, frame), STEEL, 0.02)
    cube(name + " | sill", (x, front_y - 0.12, z - height/2), (width + 0.24, 0.18, frame), METAL, 0.025)
    cube(name + " | mullion", (x, front_y - 0.14, z), (0.045, 0.035, height), STEEL, 0.01)
    if neon:
        cube(name + " | light strip", (x, front_y - 0.17, z + height/2 + 0.17), (width * 0.75, 0.035, 0.035), neon, 0.012)


def build_street_lamp():
    start = set(bpy.context.scene.objects)
    # Original modular LED streetlight: grounded base, service hatch, tapered pole,
    # outreach arm, shielded luminaire and restrained cyan identity lighting.
    cylinder("StreetLamp | weighted footing", (0, 0, 0.16), 0.34, 0.32, METAL)
    cylinder("StreetLamp | anchor collar", (0, 0, 0.38), 0.22, 0.18, STEEL)
    cylinder("StreetLamp | tapered mast lower", (0, 0, 1.72), 0.095, 2.55, METAL)
    cylinder("StreetLamp | mast upper", (0, 0, 3.48), 0.065, 1.15, STEEL)
    for z in [0.62, 1.10, 2.35, 3.05, 3.92]:
        cylinder("StreetLamp | mast coupling", (0, 0, z), 0.105 if z < 3 else 0.078, 0.075, STEEL)
    cube("StreetLamp | inspection hatch", (0, -0.092, 0.78), (0.13, 0.025, 0.25), SHUTTER, 0.018)
    cube("StreetLamp | hatch indicator", (0, -0.112, 0.86), (0.045, 0.018, 0.035), AMBER, 0.008)
    cylinder("StreetLamp | outreach socket", (0, 0, 4.02), 0.105, 0.18, METAL, (0, math.radians(90), 0))
    cylinder("StreetLamp | outreach arm", (0.56, 0, 4.08), 0.055, 1.18, STEEL, (0, math.radians(90), 0))
    cube("StreetLamp | luminaire housing", (1.14, 0, 4.02), (0.78, 0.34, 0.20), METAL, 0.07)
    cube("StreetLamp | diffuser", (1.14, -0.015, 3.905), (0.62, 0.25, 0.035), CYAN, 0.035)
    cube("StreetLamp | top service panel", (1.14, 0, 4.135), (0.54, 0.20, 0.025), STEEL, 0.018)
    for x in [0.92, 1.36]:
        cube("StreetLamp | housing fastener", (x, -0.18, 4.02), (0.035, 0.018, 0.035), AMBER, 0.008)
    export_objects(start, OUT / "street_lamp.glb")


def build_pedestrian_signal():
    start = set(bpy.context.scene.objects)
    # Modular pedestrian crossing signal with serviceable pole, visor and
    # three clearly separated illuminated aspects for isometric readability.
    cylinder("PedSignal | weighted footing", (0, 0, 0.14), 0.30, 0.28, METAL)
    cylinder("PedSignal | anchor collar", (0, 0, 0.34), 0.19, 0.14, STEEL)
    cylinder("PedSignal | support mast", (0, 0, 1.62), 0.075, 2.55, METAL)
    for z in [0.55, 1.25, 2.10, 2.78]:
        cylinder("PedSignal | mast coupling", (0, 0, z), 0.092, 0.075, STEEL)
    cube("PedSignal | service hatch", (0, -0.078, 0.82), (0.12, 0.025, 0.24), SHUTTER, 0.015)
    cube("PedSignal | hatch latch", (0.045, -0.098, 0.82), (0.025, 0.018, 0.06), AMBER, 0.006)
    cube("PedSignal | signal housing", (0, -0.03, 2.78), (0.58, 0.34, 1.12), METAL, 0.075)
    cube("PedSignal | front bezel", (0, -0.215, 2.78), (0.46, 0.035, 0.96), SHUTTER, 0.035)
    for z, material in [(3.08, AMBER), (2.78, CYAN), (2.48, MAGENTA)]:
        cylinder("PedSignal | aspect lens", (0, -0.245, z), 0.105, 0.035, material, (math.radians(90), 0, 0))
        cylinder("PedSignal | lens rim", (0, -0.226, z), 0.132, 0.025, STEEL, (math.radians(90), 0, 0))
    cube("PedSignal | pedestrian instruction plate", (0, -0.235, 2.08), (0.50, 0.035, 0.22), STEEL, 0.025)
    cube("PedSignal | tactile request button", (0.34, -0.12, 1.72), (0.12, 0.10, 0.16), AMBER, 0.025)
    cube("PedSignal | button label", (0.34, -0.177, 1.89), (0.16, 0.025, 0.06), CYAN, 0.008)
    cube("PedSignal | rear access cover", (0, 0.16, 2.78), (0.38, 0.035, 0.72), STEEL, 0.025)
    for z in [2.50, 2.62, 2.74, 2.86, 2.98]:
        cube("PedSignal | rear cooling slot", (0, 0.185, z), (0.22, 0.018, 0.025), METAL, 0.005)
    # Small service fasteners and a legible request label finish the public-facing unit.
    for x in [-0.17, 0.17]:
        for z in [2.48, 3.08]:
            cylinder("PedSignal | housing fastener", (x, -0.24, z), 0.022, 0.018, AMBER, (math.radians(90), 0, 0))
    text_mesh("APERTE", (0.17, -0.26, 2.02), 0.095, METAL, "PedSignal | request label")
    export_objects(start, OUT / "pedestrian_signal.glb")

def build_market():
    start = set(bpy.context.scene.objects)
    w, d, h = 10.0, 6.2, 8.5
    front = -d/2
    cube("LagusMarket | main shell", (0, 0, h/2), (w, d, h), CONCRETE)
    cube("LagusMarket | stone plinth", (0, 0, 0.32), (w+0.18, d+0.18, 0.64), METAL)
    # Shopfront: wide glazing, recessed entrance and shuttered service bay.
    window("LagusMarket | display", 1.15, 1.9, 4.8, 2.8, front, CYAN)
    cube("LagusMarket | entry door", (-3.55, front-0.08, 1.55), (1.45, 0.16, 3.1), METAL)
    cube("LagusMarket | door glass", (-3.55, front-0.18, 1.78), (1.12, 0.035, 2.35), GLASS)
    cube("LagusMarket | shutter bay", (-1.6, front-0.08, 1.5), (1.6, 0.12, 2.7), SHUTTER)
    for z in [0.55, 0.82, 1.09, 1.36, 1.63, 1.9, 2.17, 2.44]:
        cube("LagusMarket | shutter rib", (-1.6, front-0.16, z), (1.56, 0.045, 0.035), STEEL, 0.008)
    cube("LagusMarket | canopy", (0.0, front-0.62, 3.45), (9.2, 1.15, 0.22), FABRIC)
    for x in [-4.1, 4.1]:
        cube("LagusMarket | canopy support", (x, front-0.62, 2.85), (0.12, 0.14, 1.1), STEEL)
    cube("LagusMarket | neon sign backing", (0, front-0.16, 4.45), (7.0, 0.28, 1.0), METAL)
    text_mesh("MERCADO LAGUS", (-3.0, front-0.34, 4.18), 0.62, MAGENTA, "LagusMarket | neon lettering")
    # Upper-floor windows and external infrastructure.
    for x in [-3.1, 0, 3.1]:
        window("LagusMarket | upper window", x, 6.25, 1.55, 1.65, front, CYAN)
        cube("LagusMarket | AC unit", (x+0.9, front-0.42, 5.75), (0.72, 0.42, 0.55), STEEL)
        cube("LagusMarket | AC grille", (x+0.9, front-0.65, 5.75), (0.48, 0.035, 0.28), METAL)
    for z in [0.7, 1.2, 1.7, 2.2, 2.7, 3.2, 3.7, 4.2, 4.7, 5.2, 5.7, 6.2, 6.7, 7.2]:
        cylinder("LagusMarket | drain pipe", (4.55, front-0.24, z), 0.075, 0.5, STEEL, (0, 0, 0))
    for x in [-4.8, 4.8]:
        cube("LagusMarket | corner neon", (x, front-0.16, 4.3), (0.07, 0.08, 5.5), CYAN, 0.02)
    cube("LagusMarket | roof parapet front", (0, front-0.05, h+0.28), (w+0.2, 0.35, 0.55), METAL)
    cylinder("LagusMarket | rooftop vent", (3.3, 0.9, h+0.75), 0.45, 1.2, STEEL)
    # Small hanging sign.
    cube("LagusMarket | hanging sign", (4.0, front-0.75, 3.8), (1.15, 0.2, 0.85), MAGENTA)
    text_mesh("24H", (3.68, front-0.88, 3.62), 0.35, CONCRETE_LIGHT, "LagusMarket | 24H sign")
    # Customer-facing entrance hardware and a clear, grounded threshold.
    cube("LagusMarket | door pull handle", (-3.12, front-0.235, 1.55), (0.055, 0.07, 0.62), STEEL, 0.018)
    cube("LagusMarket | door lock plate", (-3.12, front-0.225, 1.82), (0.17, 0.045, 0.20), METAL, 0.018)
    cylinder("LagusMarket | door lock cylinder", (-3.12, front-0.255, 1.82), 0.032, 0.025, AMBER, (math.radians(90), 0, 0))
    cube("LagusMarket | entry threshold", (-3.55, front-0.38, 0.12), (1.62, 0.62, 0.12), STEEL, 0.025)
    # Compact payment pad beside the entrance, clear of the door opening.
    cube("LagusMarket | payment terminal housing", (-2.62, front-0.24, 1.28), (0.24, 0.10, 0.38), METAL, 0.025)
    cube("LagusMarket | payment terminal display", (-2.62, front-0.30, 1.34), (0.16, 0.025, 0.12), CYAN, 0.012)
    for key_x in (-2.68, -2.56):
        for key_z in (1.20, 1.25):
            cylinder("LagusMarket | payment keypad", (key_x, front-0.31, key_z), 0.018, 0.018, AMBER, (math.radians(90), 0, 0))
    export_objects(start, OUT / "lagus_market.glb")


def build_centro_commercial():
    start = set(bpy.context.scene.objects)
    # Fachada piloto do corredor comercial central: galeria de lojas com
    # térreo envidraçado, acesso recuado, letreiro, pavimento superior e
    # infraestrutura externa. Envelope 10 x 6.2 x 8.5 m para preservar
    # a implantação e a colisão já usadas pelo controlador da cena.
    w, d, h = 10.0, 6.2, 8.5
    front = -d / 2
    cube("CentroGaleria | structural shell", (0, 0, h/2), (w, d, h), CONCRETE)
    cube("CentroGaleria | mineral plinth", (0, 0, 0.34), (w+0.18, d+0.16, 0.68), METAL)
    cube("CentroGaleria | upper cornice", (0, front-0.08, 8.0), (w+0.22, 0.24, 0.30), STEEL)
    # Três lojas independentes com esquadrias, portas e faixas de luz.
    for i, x in enumerate([-3.15, 0.0, 3.15]):
        window("CentroGaleria | storefront %02d" % (i+1), x, 1.85, 2.55, 2.45, front, [CYAN, MAGENTA, AMBER][i])
        cube("CentroGaleria | shop sill %02d" % (i+1), (x, front-0.18, 0.55), (2.70, 0.22, 0.16), STEEL)
        cube("CentroGaleria | shop sign band %02d" % (i+1), (x, front-0.15, 3.35), (2.72, 0.20, 0.34), METAL)
        cube("CentroGaleria | sign light %02d" % (i+1), (x, front-0.27, 3.35), (2.28, 0.035, 0.055), [CYAN, MAGENTA, AMBER][i], 0.012)
    # Recuo central de acesso com portas duplas e puxadores.
    cube("CentroGaleria | entrance portal", (0, front-0.20, 1.55), (1.55, 0.20, 3.10), STEEL)
    cube("CentroGaleria | entrance glazing", (0, front-0.32, 1.62), (1.28, 0.035, 2.70), GLASS)
    for x in [-0.48, 0.48]:
        cube("CentroGaleria | door pull", (x, front-0.37, 1.55), (0.045, 0.045, 0.78), AMBER, 0.012)
    cube("CentroGaleria | canopy", (0, front-0.62, 3.75), (9.35, 1.15, 0.20), FABRIC)
    for x in [-4.15, 4.15]:
        cube("CentroGaleria | canopy support", (x, front-0.62, 3.12), (0.12, 0.14, 1.10), STEEL)
    cube("CentroGaleria | identity sign backing", (0, front-0.16, 4.48), (7.6, 0.28, 0.92), METAL)
    text_mesh("GALERIA CENTRO", (-3.18, front-0.34, 4.18), 0.58, CYAN, "CentroGaleria | identity lettering")
    # Pavimento superior com janelas, floreiras e guarda-corpos.
    for x in [-3.25, 0.0, 3.25]:
        window("CentroGaleria | upper window", x, 6.15, 2.05, 1.65, front, CYAN)
        cube("CentroGaleria | balcony slab", (x, front-0.48, 5.22), (2.25, 0.78, 0.16), METAL)
        cube("CentroGaleria | balcony rail", (x, front-0.86, 5.72), (2.20, 0.08, 0.78), STEEL)
        for post_x in [-0.98, -0.49, 0.0, 0.49, 0.98]:
            cube("CentroGaleria | rail baluster", (x+post_x, front-0.86, 5.72), (0.035, 0.07, 0.72), STEEL, 0.008)
        cube("CentroGaleria | planter", (x, front-0.55, 5.40), (1.10, 0.42, 0.28), FABRIC)
        for leaf_x in [-0.35, 0.0, 0.35]:
            cylinder("CentroGaleria | planter foliage", (x+leaf_x, front-0.55, 5.70), 0.12, 0.52, FOLIAGE)
    # Dutos, grelhas, caixas de ar e iluminação de contorno dão leitura de edifício usado.
    for x in [-4.55, 4.55]:
        cylinder("CentroGaleria | drain pipe", (x, front-0.22, 4.2), 0.075, 7.8, STEEL)
        cube("CentroGaleria | vertical neon", (x*0.96, front-0.18, 4.3), (0.065, 0.08, 5.2), MAGENTA, 0.015)
    for x in [-3.3, 0.0, 3.3]:
        cube("CentroGaleria | AC housing", (x, front-0.42, 7.35), (0.92, 0.48, 0.56), STEEL)
        for vent in range(5):
            cube("CentroGaleria | AC grille", (x-0.30+vent*0.15, front-0.68, 7.35), (0.035, 0.025, 0.34), METAL, 0.006)
    cube("CentroGaleria | roof parapet", (0, front-0.05, h+0.20), (w+0.25, 0.32, 0.42), METAL)
    for x in [-2.8, 2.8]:
        cylinder("CentroGaleria | roof exhaust", (x, 0.85, h+0.68), 0.34, 0.95, STEEL)
    cube("CentroGaleria | wayfinding blade", (4.92, front-0.68, 3.85), (0.85, 0.18, 1.05), MAGENTA)
    text_mesh("LOJAS", (4.58, front-0.80, 3.65), 0.22, CONCRETE_LIGHT, "CentroGaleria | blade lettering")
    export_objects(start, OUT / "centro_commercial.glb")


def build_workshop():
    start = set(bpy.context.scene.objects)
    w, d, h = 10.5, 6.4, 9.2
    front = -d/2
    cube("Workshop07 | main shell", (0, 0, h/2), (w, d, h), CONCRETE_LIGHT)
    cube("Workshop07 | reinforced base", (0, 0, 0.42), (w+0.22, d+0.18, 0.84), METAL)
    window("Workshop07 | front glass", 2.0, 2.0, 4.1, 2.6, front, AMBER)
    cube("Workshop07 | industrial shutter", (-3.2, front-0.10, 1.9), (2.35, 0.15, 3.6), SHUTTER)
    for z in [0.45, 0.8, 1.15, 1.5, 1.85, 2.2, 2.55, 2.9, 3.25]:
        cube("Workshop07 | shutter slat", (-3.2, front-0.2, z), (2.28, 0.045, 0.035), STEEL, 0.008)
    cube("Workshop07 | sign backing", (0, front-0.15, 4.45), (6.8, 0.28, 0.95), METAL)
    text_mesh("OFICINA 07", (-2.3, front-0.34, 4.2), 0.65, AMBER, "Workshop07 | sign")
    # Pipework and exhaust stacks.
    for x in [-4.45, 4.45]:
        cylinder("Workshop07 | vertical pipe", (x, front-0.25, 4.5), 0.09, 8.2, STEEL)
        for z in [1.0, 3.0, 5.0, 7.0]:
            cylinder("Workshop07 | pipe collar", (x, front-0.25, z), 0.14, 0.12, METAL)
    for x in [-2.8, 0.0, 2.8]:
        window("Workshop07 | upper window", x, 7.0, 1.25, 1.1, front, AMBER)
    for x in [-3.5, 3.5]:
        cube("Workshop07 | wall vent", (x, front-0.16, 5.5), (1.1, 0.15, 0.55), METAL)
        for z in range(0, 5):
            cube("Workshop07 | vent slat", (x, front-0.26, 5.32 + z*0.09), (0.9, 0.04, 0.025), STEEL, 0.005)
    cube("Workshop07 | roof parapet", (0, front-0.05, h+0.25), (w+0.2, 0.35, 0.5), METAL)
    for x in [-2.8, 2.8]:
        cylinder("Workshop07 | roof exhaust", (x, 0.8, h+0.75), 0.32, 1.0, STEEL)
    cube("Workshop07 | warning stripe", (0, front-0.22, 0.9), (9.0, 0.05, 0.12), AMBER, 0.01)
    export_objects(start, OUT / "workshop_07.glb")


def build_centro_civic_hub():
    start = set(bpy.context.scene.objects)
    # Edifício público/tecnológico do Centro. Mantém a caixa do antigo módulo
    # de oficina: 10.5 m de largura, 6.4 m de profundidade e 9.2 m de altura.
    w, d, h = 10.5, 6.4, 9.2
    front = -d / 2
    cube("CentroCivic | main shell", (0, 0, h/2), (w, d, h), CONCRETE)
    cube("CentroCivic | plinth", (0, 0, 0.42), (w+0.22, d+0.18, 0.84), METAL)
    # Two-level public service glazing, divided into readable bays.
    for x in [-3.35, 0.0, 3.35]:
        window("CentroCivic | lower public service bay", x, 2.05, 2.55, 2.75, front, CYAN)
        window("CentroCivic | upper office bay", x, 6.35, 2.35, 2.05, front, MAGENTA if x == 0.0 else CYAN)
        cube("CentroCivic | lower bay sill", (x, front-0.22, 0.62), (2.72, 0.24, 0.18), STEEL)
        cube("CentroCivic | upper shade", (x, front-0.20, 7.55), (2.60, 0.28, 0.16), METAL)
    # Central recessed entrance with a wide accessible threshold.
    cube("CentroCivic | entrance frame", (0, front-0.22, 1.62), (1.75, 0.22, 3.24), STEEL)
    cube("CentroCivic | double entrance glass", (0, front-0.36, 1.66), (1.48, 0.045, 2.86), GLASS)
    cube("CentroCivic | entrance divider", (0, front-0.40, 1.66), (0.055, 0.05, 2.86), METAL)
    for x in [-0.56, 0.56]:
        cube("CentroCivic | door pull", (x, front-0.44, 1.60), (0.045, 0.055, 0.82), AMBER, 0.012)
    cube("CentroCivic | canopy", (0, front-0.78, 3.55), (7.9, 1.15, 0.22), FABRIC)
    for x in [-3.65, 3.65]:
        cube("CentroCivic | canopy support", (x, front-0.78, 2.95), (0.12, 0.16, 1.1), STEEL)
    cube("CentroCivic | sign backing", (0, front-0.18, 4.55), (7.2, 0.25, 0.92), METAL)
    text_mesh("CENTRO  //  SERVICOS", (-3.0, front-0.34, 4.28), 0.48, CYAN, "CentroCivic | sign lettering")
    # Horizontal floor bands, vertical service fins and wall-mounted utilities.
    for z in [4.55, 8.55]:
        cube("CentroCivic | facade belt", (0, front-0.12, z), (w+0.12, 0.24, 0.18), STEEL)
    for x in [-4.8, 4.8]:
        cube("CentroCivic | vertical light fin", (x, front-0.18, 4.6), (0.10, 0.12, 7.4), CYAN, 0.018)
        cylinder("CentroCivic | drain pipe", (x, front-0.28, 4.2), 0.07, 8.0, STEEL)
    for x in [-3.4, 0.0, 3.4]:
        cube("CentroCivic | HVAC housing", (x, front-0.38, 8.0), (0.92, 0.48, 0.56), STEEL)
        for slot in range(5):
            cube("CentroCivic | HVAC grille", (x-0.30+slot*0.15, front-0.64, 8.0), (0.035, 0.025, 0.34), METAL, 0.006)
    # Roof parapet and paired exhaust stacks remain inside the source envelope.
    cube("CentroCivic | roof parapet", (0, front-0.05, h+0.16), (w+0.22, 0.30, 0.32), METAL)
    for x in [-2.9, 2.9]:
        cylinder("CentroCivic | roof exhaust", (x, 0.75, h+0.45), 0.28, 0.65, STEEL)
    cube("CentroCivic | public access marker", (4.92, front-0.55, 3.75), (0.72, 0.16, 0.82), MAGENTA)
    text_mesh("INFO", (4.65, front-0.66, 3.58), 0.22, CONCRETE_LIGHT, "CentroCivic | info marker")
    export_objects(start, OUT / "centro_civic_hub.glb")


def build_centro_residential_gallery():
    start = set(bpy.context.scene.objects)
    # Mixed-use residential gallery: active shopfront at street level and
    # compact apartments above. Same 10.5 x 6.4 m footprint as the replaced block.
    w, d, h = 10.5, 6.4, 8.8
    front = -d / 2
    cube("CentroLiving | main shell", (0, 0, h/2), (w, d, h), CONCRETE_LIGHT)
    cube("CentroLiving | stone base", (0, 0, 0.38), (w+0.22, d+0.18, 0.76), METAL)
    # Three ground-floor commercial bays with shutters, glazing and individual signs.
    for index, x in enumerate([-3.35, 0.0, 3.35]):
        window("CentroLiving | shopfront", x, 1.85, 2.45, 2.35, front, [AMBER, CYAN, MAGENTA][index])
        cube("CentroLiving | shop sign band", (x, front-0.18, 3.30), (2.72, 0.22, 0.38), METAL)
        cube("CentroLiving | shop sign light", (x, front-0.31, 3.30), (2.2, 0.035, 0.055), [AMBER, CYAN, MAGENTA][index], 0.012)
        cube("CentroLiving | shop sill", (x, front-0.20, 0.52), (2.66, 0.24, 0.16), STEEL)
        # Individual shop identity, shaded display edge and accessible threshold.
        text_mesh(["MERCADO NEXO", "CAFE DA PRACA", "ATELIE DIGITAL"][index],
                  (x-1.05, front-0.34, 3.18), 0.16, [AMBER, CYAN, MAGENTA][index],
                  "CentroLiving | shop name")
        cube("CentroLiving | shop canopy", (x, front-0.62, 3.02), (2.82, 0.82, 0.12), FABRIC)
        cube("CentroLiving | shop canopy light", (x, front-1.04, 2.94), (2.40, 0.035, 0.035), [AMBER, CYAN, MAGENTA][index], 0.008)
        cube("CentroLiving | shop entry threshold", (x, front-0.42, 0.12), (2.40, 0.58, 0.12), STEEL, 0.018)
        for handle_x in [x-0.52, x+0.52]:
            cube("CentroLiving | shop door pull", (handle_x, front-0.39, 1.55), (0.045, 0.06, 0.54), AMBER, 0.012)
    # Separate residential entrance and shaded canopy.
    cube("CentroLiving | residential door frame", (-4.55, front-0.20, 1.35), (1.15, 0.22, 2.7), STEEL)
    cube("CentroLiving | residential door glass", (-4.55, front-0.34, 1.40), (0.90, 0.04, 2.35), GLASS)
    cube("CentroLiving | residential canopy", (-4.55, front-0.68, 2.88), (1.95, 0.92, 0.18), FABRIC)
    cube("CentroLiving | building identity sign", (0, front-0.17, 4.25), (7.1, 0.22, 0.55), METAL)
    text_mesh("GALERIA  //  MORAR E COMPRAR", (-3.05, front-0.32, 4.08), 0.34, CYAN, "CentroLiving | sign lettering")
    # Two upper residential levels with balconies and privacy screens.
    for floor, z in enumerate([5.45, 7.45]):
        for x in [-3.25, 0.0, 3.25]:
            window("CentroLiving | apartment window", x, z, 1.75, 1.28, front, CYAN if floor == 0 else MAGENTA)
            cube("CentroLiving | balcony slab", (x, front-0.48, z-0.78), (2.10, 0.78, 0.14), STEEL)
            cube("CentroLiving | balcony rail top", (x, front-0.86, z-0.30), (2.08, 0.07, 0.08), METAL)
            for post in [-0.84, -0.42, 0.0, 0.42, 0.84]:
                cube("CentroLiving | balcony baluster", (x+post, front-0.86, z-0.54), (0.035, 0.055, 0.48), STEEL, 0.008)
        cube("CentroLiving | floor band", (0, front-0.10, z-1.02), (w+0.1, 0.20, 0.12), METAL)
    # Utility hardware, planters and roofline details give the building a lived-in read.
    for x in [-4.8, 4.8]:
        cube("CentroLiving | vertical neon trim", (x, front-0.14, 4.4), (0.08, 0.08, 7.6), MAGENTA, 0.018)
        cylinder("CentroLiving | rain pipe", (x, front-0.25, 4.2), 0.07, 8.0, STEEL)
    for x in [-3.4, 0.0, 3.4]:
        cube("CentroLiving | AC unit", (x, front-0.42, 6.45), (0.72, 0.42, 0.46), STEEL)
        for vent in range(4):
            cube("CentroLiving | AC grille", (x-0.22+vent*0.145, front-0.66, 6.45), (0.028, 0.025, 0.28), METAL, 0.005)
        cube("CentroLiving | planter", (x, front-0.52, 5.10), (0.86, 0.38, 0.28), FABRIC)
        cylinder("CentroLiving | planter foliage", (x, front-0.52, 5.35), 0.16, 0.42, FOLIAGE)
    cube("CentroLiving | roof parapet", (0, front-0.05, h+0.18), (w+0.2, 0.30, 0.36), METAL)
    for x in [-2.6, 2.6]:
        cylinder("CentroLiving | rooftop tank", (x, 0.78, h+0.50), 0.32, 0.78, STEEL)
    export_objects(start, OUT / "centro_residential_gallery.glb")


def build_centro_gallery_annex():
    start = set(bpy.context.scene.objects)
    # Narrow companion wing fills the existing frontage gap without overlapping
    # the Richelieu atelier or the mixed-use gallery; both shops face the avenue.
    w, d, h = 4.5, 6.4, 8.8
    front = -d / 2
    cube("CentroGalleryAnnex | main shell", (0, 0, h/2), (w, d, h), CONCRETE_LIGHT)
    cube("CentroGalleryAnnex | reinforced base", (0, 0, 0.38), (w+0.16, d+0.16, 0.76), METAL)
    # Two compact commercial bays frame a shared, clearly marked pedestrian entry.
    for index, x in enumerate([-1.48, 1.48]):
        tint = AMBER if index == 0 else CYAN
        window("CentroGalleryAnnex | shopfront", x, 1.72, 1.18, 2.15, front, tint)
        cube("CentroGalleryAnnex | shop sign plate", (x, front-0.18, 3.10), (1.28, 0.20, 0.34), METAL)
        cube("CentroGalleryAnnex | shop sign glow", (x, front-0.30, 3.10), (1.02, 0.035, 0.045), tint, 0.01)
        text_mesh("LOJA 0%d" % (index+4), (x-0.40, front-0.34, 3.02), 0.15, tint,
                  "CentroGalleryAnnex | shop label")
        cube("CentroGalleryAnnex | shop sill", (x, front-0.20, 0.48), (1.34, 0.22, 0.14), STEEL)
    cube("CentroGalleryAnnex | shared entry frame", (0, front-0.18, 1.42), (0.92, 0.20, 2.84), STEEL)
    cube("CentroGalleryAnnex | shared entry glass", (0, front-0.31, 1.48), (0.68, 0.035, 2.50), GLASS)
    cube("CentroGalleryAnnex | entry divider", (0, front-0.34, 1.48), (0.045, 0.045, 2.50), METAL)
    for x in [-0.27, 0.27]:
        cube("CentroGalleryAnnex | entry pull", (x, front-0.38, 1.42), (0.035, 0.05, 0.66), AMBER, 0.01)
    cube("CentroGalleryAnnex | shared threshold", (0, front-0.48, 0.12), (1.16, 0.72, 0.12), STEEL, 0.02)
    cube("CentroGalleryAnnex | rain canopy", (0, front-0.68, 3.72), (4.10, 1.02, 0.16), FABRIC)
    for x in [-1.82, 1.82]:
        cube("CentroGalleryAnnex | canopy support", (x, front-0.68, 3.12), (0.09, 0.12, 1.18), STEEL)
    cube("CentroGalleryAnnex | identity panel", (0, front-0.18, 4.45), (4.10, 0.22, 0.66), METAL)
    text_mesh("GALERIA CENTRO", (-1.62, front-0.34, 4.27), 0.30, CYAN,
              "CentroGalleryAnnex | identity lettering")
    for x in [-1.20, 1.20]:
        window("CentroGalleryAnnex | upper office window", x, 6.20, 1.10, 1.32, front, MAGENTA)
        cube("CentroGalleryAnnex | upper sill", (x, front-0.22, 5.48), (1.30, 0.24, 0.12), STEEL)
    cube("CentroGalleryAnnex | floor band", (0, front-0.10, 5.10), (w+0.12, 0.20, 0.14), METAL)
    for x in [-2.0, 2.0]:
        cube("CentroGalleryAnnex | vertical neon trim", (x, front-0.14, 4.35), (0.07, 0.08, 7.4), CYAN, 0.015)
        cylinder("CentroGalleryAnnex | rain pipe", (x, front-0.24, 4.25), 0.055, 8.0, STEEL)
    cube("CentroGalleryAnnex | roof parapet", (0, front-0.05, h+0.16), (w+0.18, 0.28, 0.32), METAL)
    for x in [-1.15, 1.15]:
        cube("CentroGalleryAnnex | roof service unit", (x, 0.75, h+0.34), (0.72, 0.72, 0.42), STEEL)
        for slot in range(3):
            cube("CentroGalleryAnnex | service grille", (x-0.20+slot*0.20, 0.36, h+0.34), (0.035, 0.025, 0.22), METAL, 0.005)
    export_objects(start, OUT / "centro_gallery_annex.glb")


def build_residential():
    start = set(bpy.context.scene.objects)
    w, d, h = 9.0, 6.0, 10.5
    front = -d/2
    cube("LagoaResidential | main shell", (0, 0, h/2), (w, d, h), CONCRETE)
    cube("LagoaResidential | base", (0, 0, 0.35), (w+0.2, d+0.2, 0.7), METAL)
    for floor, z in enumerate([2.0, 5.1, 8.2], start=1):
        for x in [-2.75, 0, 2.75]:
            window("LagoaResidential | apartment window", x, z, 1.65, 1.85, front, CYAN if floor != 2 else MAGENTA)
            # Projecting balconies with rails and side brackets.
            cube("LagoaResidential | balcony slab", (x, front-0.55, z-0.95), (2.25, 1.0, 0.16), STEEL)
            cube("LagoaResidential | balcony rail top", (x, front-1.0, z-0.35), (2.25, 0.08, 0.08), METAL)
            for post in [-1.0, -0.5, 0.0, 0.5, 1.0]:
                cube("LagoaResidential | balcony rail", (x+post, front-1.0, z-0.65), (0.045, 0.06, 0.58), STEEL, 0.01)
        # Floor separation bands and small utility conduits.
        cube("LagoaResidential | floor band", (0, front-0.06, z-1.35), (w+0.1, 0.2, 0.14), METAL)
    for x in [-3.9, 3.9]:
        cube("LagoaResidential | vertical cyan strip", (x, front-0.14, h/2), (0.08, 0.08, h-0.6), CYAN, 0.02)
    for x in [-3.4, 3.4]:
        cube("LagoaResidential | AC unit", (x, front-0.55, 3.6), (0.75, 0.45, 0.52), STEEL)
        cube("LagoaResidential | AC grille", (x, front-0.8, 3.6), (0.52, 0.04, 0.28), METAL)
    cube("LagoaResidential | entry door", (-2.9, front-0.1, 1.25), (1.5, 0.16, 2.5), METAL)
    cube("LagoaResidential | door glass", (-2.9, front-0.2, 1.45), (1.1, 0.04, 1.85), GLASS)
    # Subtle physical access hardware gives the residential entrance a finished, usable read.
    cube("LagoaResidential | door pull handle", (-2.48, front-0.255, 1.35), (0.055, 0.07, 0.58), STEEL, 0.018)
    cube("LagoaResidential | door lock plate", (-2.48, front-0.252, 1.72), (0.18, 0.045, 0.22), METAL, 0.018)
    cylinder("LagoaResidential | door lock cylinder", (-2.48, front-0.282, 1.73), 0.035, 0.025, AMBER, (math.radians(90), 0, 0))
    cube("LagoaResidential | entry threshold", (-2.9, front-0.48, 0.12), (1.72, 0.72, 0.12), STEEL, 0.025)
    cube("LagoaResidential | sign panel", (0.6, front-0.16, 1.2), (3.6, 0.2, 0.55), METAL)
    text_mesh("LAGOA  //  RESIDENCIAL", (-0.95, front-0.29, 1.05), 0.28, CYAN, "LagoaResidential | entry sign")
    cube("LagoaResidential | rooftop parapet", (0, front-0.05, h+0.25), (w+0.2, 0.35, 0.5), METAL)
    cylinder("LagoaResidential | water tank", (2.6, 0.6, h+1.0), 0.72, 1.7, STEEL)

    # Residential entrance receives a shaded threshold, readable address plaque,
    # low-maintenance planting and visible utility details at pedestrian height.
    cube("LagoaResidential | entrance canopy", (-2.9, front-0.82, 2.72), (2.35, 1.25, 0.16), FABRIC)
    for x in [-3.85, -1.95]:
        cube("LagoaResidential | canopy bracket", (x, front-0.78, 2.35), (0.09, 0.12, 0.72), STEEL)
    cube("LagoaResidential | address plaque", (0.65, front-0.31, 2.05), (2.25, 0.10, 0.52), CONCRETE_LIGHT)
    text_mesh("LAGOA DA PORTA", (-0.30, front-0.39, 1.91), 0.25, CYAN, "LagoaResidential | address plaque lettering")
    for x in [-4.0, -1.75]:
        cube("LagoaResidential | planter", (x, front-0.72, 0.48), (0.82, 0.62, 0.78), METAL)
        cylinder("LagoaResidential | planter foliage", (x, front-0.72, 1.10), 0.34, 0.72, FABRIC)

        # Layered leaf blades replace the placeholder shrub silhouette with
        # readable low-maintenance greenery at pedestrian camera distance.
        for leaf_index, (dx, dz, tilt) in enumerate([
            (-0.20, 1.17, -24), (-0.08, 1.34, -10), (0.08, 1.30, 12),
            (0.20, 1.16, 26), (0.00, 1.48, 0), (-0.25, 1.34, -38),
            (0.25, 1.34, 38)
        ]):
            leaf = cube("LagoaResidential | planter leaf %02d" % leaf_index,
                        (x+dx, front-0.72, dz), (0.13, 0.12, 0.58), FOLIAGE, 0.045)
            leaf.rotation_euler[1] = math.radians(tilt)
    cube("LagoaResidential | utility meter housing", (4.15, front-0.18, 1.55), (0.42, 0.22, 0.68), STEEL)
    cube("LagoaResidential | utility meter display", (4.15, front-0.31, 1.62), (0.25, 0.035, 0.18), CYAN, 0.012)

    # Entrance lighting: a shielded wall sconce and two warm canopy downlights.
    # These are visual-only fixtures and do not change collision or interaction layout.
    cube("LagoaResidential | entrance sconce housing", (-1.88, front-0.30, 3.08), (0.34, 0.16, 0.42), METAL, 0.035)
    cube("LagoaResidential | entrance sconce diffuser", (-1.88, front-0.395, 3.08), (0.22, 0.035, 0.27), AMBER, 0.025)
    for x in [-3.55, -2.35]:
        cylinder("LagoaResidential | canopy downlight bezel", (x, front-0.78, 2.61), 0.095, 0.055, METAL)
        cylinder("LagoaResidential | canopy downlight lens", (x, front-0.78, 2.575), 0.062, 0.025, AMBER)

    # Everyday entrance details: a resident intercom and a secure parcel box.
    # They remain visual-only so the established interaction/collision layout is unchanged.
    cube("LagoaResidential | intercom housing", (-1.72, front-0.24, 1.78), (0.34, 0.16, 0.62), METAL, 0.025)
    cube("LagoaResidential | intercom display", (-1.72, front-0.335, 1.94), (0.22, 0.035, 0.13), CYAN, 0.012)
    for button_z in [1.78, 1.66]:
        cylinder("LagoaResidential | intercom call button", (-1.72, front-0.35, button_z), 0.035, 0.035, AMBER, (math.radians(90), 0, 0))
    cube("LagoaResidential | intercom speaker", (-1.72, front-0.34, 1.53), (0.18, 0.025, 0.055), STEEL, 0.008)
    cube("LagoaResidential | parcel box", (2.45, front-0.20, 1.15), (0.78, 0.28, 0.92), METAL, 0.035)
    cube("LagoaResidential | parcel box door", (2.45, front-0.36, 1.18), (0.62, 0.045, 0.62), STEEL, 0.018)
    cube("LagoaResidential | parcel box status light", (2.45, front-0.39, 1.52), (0.12, 0.025, 0.035), CYAN, 0.008)
    text_mesh("ENCOMENDAS", (2.08, front-0.405, 0.99), 0.13, AMBER, "LagoaResidential | parcel box label")

    # Compact rooftop photovoltaic array; kept within the parapet footprint.
    for row in range(2):
        for column in range(3):
            panel_x = -2.6 + float(column) * 1.05
            panel_y = 0.35 + float(row) * 1.05
            cube("LagoaResidential | photovoltaic panel", (panel_x, panel_y, h+0.34), (0.92, 0.82, 0.07), GLASS, 0.025)
            cube("LagoaResidential | photovoltaic cell line", (panel_x, panel_y, h+0.385), (0.78, 0.025, 0.012), CYAN, 0.004)
    # Utility riser and floor markers make the residential block read as a lived-in building.
    for z in [0.8, 1.8, 2.8, 3.8, 4.8, 5.8, 6.8, 7.8, 8.8, 9.8]:
        cylinder("LagoaResidential | rainwater downpipe", (4.38, front-0.34, z), 0.055, 1.0, STEEL)
    for z in [3.55, 6.65, 9.75]:
        cube("LagoaResidential | floor number plate", (3.55, front-0.22, z), (0.42, 0.10, 0.26), METAL, 0.018)
        text_mesh(str(int((z + 0.5) / 3.1)), (3.43, front-0.30, z-0.07), 0.18, AMBER, "LagoaResidential | floor number")
    # Slim balcony planters use a compact trough and individually modeled leaves.
    # Their shallow profile stays within the existing balcony projection.
    for x in [-2.75, 0.0, 2.75]:
        cube("LagoaResidential | balcony planter ledge", (x, front-1.08, 4.35), (1.05, 0.22, 0.12), METAL, 0.025)
        cube("LagoaResidential | balcony planter trough", (x, front-1.08, 4.49), (0.92, 0.18, 0.16), STEEL, 0.025)
        for leaf_index, (leaf_x, leaf_z, tilt) in enumerate([
            (-0.32, 4.70, -28), (-0.16, 4.78, -12), (0.0, 4.73, 0),
            (0.16, 4.79, 14), (0.32, 4.70, 28)
        ]):
            leaf = cube("LagoaResidential | balcony planter leaf %02d" % leaf_index,
                        (x+leaf_x, front-1.08, leaf_z), (0.11, 0.10, 0.34), FOLIAGE, 0.035)
            leaf.rotation_euler[1] = math.radians(tilt)

    # Lightweight balcony sunshades add lived-in variation and stronger facade depth.
    # They are visual-only, stay inside each balcony footprint and do not alter gameplay collision.
    for floor_index, z in enumerate([2.0, 5.1, 8.2]):
        for column_index, x in enumerate([-2.75, 0.0, 2.75]):
            shade_material = FABRIC if (floor_index + column_index) % 2 == 0 else METAL
            cube("LagoaResidential | balcony sunshade",
                 (x, front - 0.78, z + 0.92), (1.92, 0.72, 0.10), shade_material, 0.025)
            for support_x in [x - 0.82, x + 0.82]:
                cube("LagoaResidential | sunshade bracket",
                     (support_x, front - 0.48, z + 0.72), (0.07, 0.46, 0.34), STEEL, 0.012)

    export_objects(start, OUT / "lagoa_residential.glb")


def build_richelieu_atelier():
    start = set(bpy.context.scene.objects)
    # Local textile craft reimagined as a cyberpunk storefront: deep shade,
    # pale plaster, stitched geometric panels and a visible workshop upstairs.
    w, d, h = 9.5, 6.2, 8.2
    front = -d / 2
    cube("RichelieuAtelier | main shell", (0, 0, h / 2), (w, d, h), CONCRETE_LIGHT)
    cube("RichelieuAtelier | dark stone plinth", (0, 0, 0.34), (w + 0.22, d + 0.18, 0.68), METAL)

    # Ground-floor display and recessed entrance.
    cube("RichelieuAtelier | display glass", (1.45, front - 0.07, 1.95), (4.35, 0.10, 2.85), GLASS)
    for x in [-0.78, 0.68, 2.14, 3.60]:
        cube("RichelieuAtelier | display mullion", (x, front - 0.15, 1.95), (0.075, 0.12, 2.95), STEEL, 0.012)
    cube("RichelieuAtelier | entry frame", (-3.35, front - 0.12, 1.58), (1.55, 0.18, 3.16), METAL)
    cube("RichelieuAtelier | entry glass", (-3.35, front - 0.23, 1.68), (1.18, 0.045, 2.55), CYAN, 0.02)
    cube("RichelieuAtelier | door handle", (-2.92, front - 0.29, 1.55), (0.045, 0.055, 0.72), AMBER, 0.012)
    # Finished access hardware: threshold, keyed lock and a discreet workshop entry reader.
    cube("RichelieuAtelier | stone entry threshold", (-3.35, front - 0.34, 0.12), (1.68, 0.42, 0.16), STEEL, 0.035)
    cube("RichelieuAtelier | lock escutcheon", (-3.32, front - 0.285, 1.48), (0.13, 0.045, 0.24), METAL, 0.018)
    cylinder("RichelieuAtelier | door lock cylinder", (-3.32, front - 0.318, 1.49), 0.038, 0.035, AMBER, (math.radians(90), 0, 0))
    cube("RichelieuAtelier | access reader housing", (-4.48, front - 0.22, 1.72), (0.24, 0.12, 0.42), METAL, 0.025)
    cube("RichelieuAtelier | access reader display", (-4.48, front - 0.292, 1.84), (0.15, 0.025, 0.09), CYAN, 0.01)
    for button_z in [1.70, 1.62, 1.54]:
        cylinder("RichelieuAtelier | access reader key", (-4.48, front - 0.305, button_z), 0.018, 0.025, AMBER, (math.radians(90), 0, 0))

    # Textile awning with alternating fabric bands and visible supports.
    for index in range(9):
        x = -4.15 + index * 1.04
        cube("RichelieuAtelier | awning fabric %02d" % index,
             (x, front - 0.72, 3.48), (0.98, 1.18, 0.16),
             FABRIC if index % 2 == 0 else CONCRETE_LIGHT, 0.025)
    for x in [-4.35, 4.35]:
        cube("RichelieuAtelier | awning support", (x, front - 0.72, 2.82), (0.12, 0.16, 1.25), STEEL)

    # Signage and a restrained stitched motif instead of generic neon branding.
    cube("RichelieuAtelier | sign backing", (0.0, front - 0.18, 4.45), (7.25, 0.30, 0.92), METAL)
    text_mesh("CASA DO RICHELIEU", (-3.15, front - 0.37, 4.18), 0.52, AMBER, "RichelieuAtelier | sign")
    cube("RichelieuAtelier | stitch line upper", (0.0, front - 0.22, 5.05), (6.75, 0.06, 0.055), MAGENTA, 0.01)
    cube("RichelieuAtelier | stitch line lower", (0.0, front - 0.22, 3.88), (6.75, 0.06, 0.055), CYAN, 0.01)
    for x in [-2.55, -1.70, -0.85, 0.0, 0.85, 1.70, 2.55]:
        motif = cube("RichelieuAtelier | embroidery diamond", (x, front - 0.27, 4.46), (0.28, 0.07, 0.28), AMBER, 0.012)
        motif.rotation_euler[1] = math.radians(45)

    # Upper-floor workshop windows with deep reveals and textile display panels.
    for x in [-3.0, 0.0, 3.0]:
        cube("RichelieuAtelier | upper window frame", (x, front - 0.10, 6.45), (1.92, 0.16, 1.42), METAL)
        cube("RichelieuAtelier | upper window glass", (x, front - 0.20, 6.45), (1.62, 0.045, 1.12), GLASS)
        cube("RichelieuAtelier | upper sill", (x, front - 0.28, 5.70), (2.10, 0.32, 0.12), STEEL)
        cube("RichelieuAtelier | loom light", (x, front - 0.25, 7.18), (1.10, 0.035, 0.045), CYAN, 0.01)

    # Side ventilation, roof water reserve and practical urban infrastructure.
    for z in [1.0, 1.8, 2.6, 3.4, 4.2, 5.0, 5.8, 6.6]:
        cube("RichelieuAtelier | side vent", (4.78, -0.15, z), (0.10, 0.62, 0.12), STEEL, 0.015)
    cube("RichelieuAtelier | roof parapet", (0, front - 0.04, h + 0.22), (w + 0.18, 0.32, 0.44), METAL)
    cylinder("RichelieuAtelier | roof water tank", (2.85, 0.75, h + 0.85), 0.58, 1.35, STEEL)
    for x in [-4.55, 4.55]:
        cube("RichelieuAtelier | facade edge light", (x, front - 0.18, 4.15), (0.07, 0.08, 6.9), CYAN, 0.015)

    export_objects(start, OUT / "richelieu_atelier.glb")

def export_objects(before, path):
    bpy.ops.object.select_all(action="DESELECT")
    created = [obj for obj in bpy.context.scene.objects if obj not in before]
    mesh_objects = [obj for obj in created if obj.type == "MESH"]
    if not mesh_objects:
        raise RuntimeError("No mesh geometry generated for " + path.name)

    # Apply edge treatment before joining so every part retains its bevels.
    for obj in mesh_objects:
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        for modifier in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)

    # One mesh object per building, with material surfaces preserved.
    bpy.ops.object.select_all(action="DESELECT")
    for obj in mesh_objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objects[0]
    bpy.ops.object.join()
    joined = bpy.context.object
    joined.name = path.stem + "_CombinedMesh"

    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_materials="EXPORT",
    )
    bpy.ops.object.delete(use_global=False)
    print("STREET_ASSET_CREATED", path)


def build_street_bin():
    start = set(bpy.context.scene.objects)
    # Compact municipal container with separated lid, service panels and reflective trim.
    cube("StreetBin | reinforced body", (0, 0, 0.62), (0.92, 0.82, 1.18), SHUTTER)
    cube("StreetBin | front inset", (0, -0.425, 0.65), (0.66, 0.035, 0.72), METAL)
    for z in [0.36, 0.52, 0.68, 0.84, 1.0]:
        cube("StreetBin | front rib", (0, -0.45, z), (0.62, 0.035, 0.035), STEEL, 0.008)
    cube("StreetBin | lid", (0, 0, 1.25), (1.02, 0.9, 0.14), METAL)
    cube("StreetBin | cyan identity strip", (0, -0.47, 1.08), (0.72, 0.035, 0.07), CYAN, 0.012)
    cube("StreetBin | warning stripe", (0, -0.47, 0.18), (0.72, 0.035, 0.08), AMBER, 0.01)
    for x in [-0.34, 0.34]:
        cylinder("StreetBin | wheel", (x, 0.28, 0.12), 0.13, 0.10, STEEL, (math.radians(90), 0, 0))
        cube("StreetBin | side handle", (x * 1.45, 0, 0.86), (0.12, 0.28, 0.08), STEEL)
    cube("StreetBin | rear hinge", (0, 0.39, 1.20), (0.56, 0.08, 0.10), STEEL)
    # A recessed top deposit throat, protective rim and service-side latch
    # clarify how the municipal container is used at close camera distance.
    cube("StreetBin | deposit throat gasket", (0, -0.06, 1.326), (0.64, 0.43, 0.025), SHUTTER, 0.025)
    cube("StreetBin | deposit opening", (0, -0.06, 1.343), (0.48, 0.27, 0.018), METAL, 0.018)
    cube("StreetBin | deposit flap", (0, -0.06, 1.36), (0.40, 0.055, 0.018), STEEL, 0.008)
    cube("StreetBin | service latch", (0.38, -0.47, 0.88), (0.07, 0.035, 0.16), AMBER, 0.012)
    cube("StreetBin | service latch inset", (0.38, -0.492, 0.88), (0.025, 0.012, 0.08), METAL, 0.004)
    export_objects(start, OUT / "street_bin.glb")

def build_street_bench():
    start = set(bpy.context.scene.objects)
    # Public-space bench: timber composite slats and dark cast-metal frame.
    for z in [0.52, 0.68, 0.84, 1.0]:
        cube("StreetBench | back slat", (0, 0.32, z), (1.85, 0.10, 0.12), FABRIC, 0.035)
    for y in [-0.22, -0.02, 0.18]:
        cube("StreetBench | seat slat", (0, y, 0.48), (1.9, 0.12, 0.10), CONCRETE_LIGHT, 0.025)
    for x in [-0.72, 0.72]:
        cube("StreetBench | side support", (x, 0.05, 0.30), (0.12, 0.72, 0.58), METAL)
        cube("StreetBench | back upright", (x, 0.32, 0.75), (0.10, 0.12, 0.95), STEEL)
        cube("StreetBench | foot", (x, -0.02, 0.08), (0.38, 0.78, 0.12), METAL)
        # Short, rounded armrests and exposed mounting bolts add a finished public-furniture detail.
        cube("StreetBench | armrest", (x, -0.015, 0.91), (0.17, 0.58, 0.075), STEEL, 0.035)
        for bolt_z in [0.22, 0.43]:
            cylinder("StreetBench | support fixing", (x, -0.335, bolt_z), 0.035, 0.025, AMBER, (math.radians(90), 0, 0))
    cube("StreetBench | cyan end cap", (-0.96, 0.0, 0.5), (0.07, 0.72, 0.12), CYAN, 0.015)
    export_objects(start, OUT / "street_bench.glb")

def build_public_terminal():
    start = set(bpy.context.scene.objects)
    # Original transit / municipal access terminal with readable illuminated screen.
    cube("Terminal | pedestal", (0, 0, 0.16), (0.86, 0.72, 0.32), METAL)
    cube("Terminal | body", (0, 0, 1.12), (0.78, 0.52, 1.72), CONCRETE)
    cube("Terminal | screen bezel", (0, -0.285, 1.42), (0.62, 0.045, 0.72), METAL)
    cube("Terminal | active screen", (0, -0.315, 1.43), (0.52, 0.025, 0.60), CYAN, 0.025)
    cube("Terminal | status bar", (0, -0.34, 1.78), (0.34, 0.018, 0.035), AMBER, 0.008)
    for x in [-0.20, 0, 0.20]:
        cylinder("Terminal | tactile key", (x, -0.32, 0.91), 0.045, 0.035, STEEL, (math.radians(90), 0, 0))
    cube("Terminal | lower service hatch", (0, -0.28, 0.48), (0.54, 0.035, 0.32), SHUTTER)
    for z in [0.40, 0.48, 0.56]:
        cube("Terminal | hatch vent", (0, -0.31, z), (0.40, 0.018, 0.018), STEEL, 0.004)
    cube("Terminal | side light", (0.405, 0, 1.3), (0.035, 0.30, 0.65), MAGENTA, 0.01)
    cube("Terminal | canopy", (0, 0, 2.05), (1.02, 0.76, 0.12), METAL)
    cube("Terminal | canopy glow", (0, -0.12, 2.12), (0.72, 0.035, 0.025), CYAN, 0.008)
    # Accessibility and service details: audio grille, help key and tactile guidance.
    cube("Terminal | audio speaker grille", (0, -0.322, 0.72), (0.30, 0.025, 0.10), STEEL, 0.012)
    for index in range(5):
        cube("Terminal | speaker slot", (-0.10 + index * 0.05, -0.34, 0.72), (0.012, 0.012, 0.065), METAL, 0.004)
    cube("Terminal | help label plate", (0, -0.316, 0.62), (0.38, 0.025, 0.07), METAL, 0.008)
    cylinder("Terminal | assistance button", (0.28, -0.325, 0.91), 0.055, 0.035, AMBER, (math.radians(90), 0, 0))
    cube("Terminal | tactile access marker", (-0.27, -0.322, 0.91), (0.10, 0.025, 0.10), STEEL, 0.012)
    export_objects(start, OUT / "public_terminal.glb")

build_market()
build_centro_commercial()
build_centro_civic_hub()
build_centro_residential_gallery()
build_centro_gallery_annex()
build_workshop()
build_residential()
build_richelieu_atelier()
build_street_bin()
build_street_bench()
build_public_terminal()
build_street_lamp()
build_pedestrian_signal()
