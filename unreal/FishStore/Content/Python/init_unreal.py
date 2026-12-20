"""Runs automatically when the Unreal Editor opens this project (Python Editor Script Plugin).

The game builds its whole world from code, like the Godot version. It only needs two base materials
with a few parameters, which this script creates the first time the project is opened:

  /Game/FishStore/Materials/M_FSSolid  opaque:      Color, Roughness, Metallic, Emissive
  /Game/FishStore/Materials/M_FSGlass  translucent: Color, Opacity, Roughness, Emissive

The game falls back to the engine's basic shape material if they are missing (no see-through glass).
"""
import unreal

FOLDER = "/Game/FishStore/Materials"


def _scalar(mat, name, default, x, y):
    mel = unreal.MaterialEditingLibrary
    e = mel.create_material_expression(mat, unreal.MaterialExpressionScalarParameter, x, y)
    e.set_editor_property("parameter_name", name)
    e.set_editor_property("default_value", default)
    return e


def _make(name, translucent):
    path = FOLDER + "/" + name
    if unreal.EditorAssetLibrary.does_asset_exist(path):
        return
    tools = unreal.AssetToolsHelpers.get_asset_tools()
    mat = tools.create_asset(name, FOLDER, unreal.Material, unreal.MaterialFactoryNew())
    mel = unreal.MaterialEditingLibrary
    if translucent:
        mat.set_editor_property("blend_mode", unreal.BlendMode.BLEND_TRANSLUCENT)
        mat.set_editor_property("two_sided", True)
        mat.set_editor_property("translucency_lighting_mode",
                                unreal.TranslucencyLightingMode.TLM_SURFACE_PER_PIXEL_LIGHTING)
    col = mel.create_material_expression(mat, unreal.MaterialExpressionVectorParameter, -600, 0)
    col.set_editor_property("parameter_name", "Color")
    col.set_editor_property("default_value", unreal.LinearColor(1.0, 1.0, 1.0, 1.0))
    mel.connect_material_property(col, "", unreal.MaterialProperty.MP_BASE_COLOR)
    rough = _scalar(mat, "Roughness", 0.5, -600, 200)
    mel.connect_material_property(rough, "", unreal.MaterialProperty.MP_ROUGHNESS)
    if translucent:
        op = _scalar(mat, "Opacity", 0.25, -600, 300)
        mel.connect_material_property(op, "", unreal.MaterialProperty.MP_OPACITY)
    else:
        metal = _scalar(mat, "Metallic", 0.0, -600, 300)
        mel.connect_material_property(metal, "", unreal.MaterialProperty.MP_METALLIC)
    emit = _scalar(mat, "Emissive", 0.0, -600, 400)
    mul = mel.create_material_expression(mat, unreal.MaterialExpressionMultiply, -300, 400)
    mel.connect_material_expressions(col, "", mul, "A")
    mel.connect_material_expressions(emit, "", mul, "B")
    mel.connect_material_property(mul, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)
    mel.recompile_material(mat)
    unreal.EditorAssetLibrary.save_asset(path)
    unreal.log("FishStore: created material " + path)


try:
    _make("M_FSSolid", False)
    _make("M_FSGlass", True)
except Exception as e:  # never stop the editor from opening
    unreal.log_warning("FishStore: could not create base materials: %s" % e)
