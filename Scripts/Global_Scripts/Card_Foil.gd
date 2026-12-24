class_name CardFoil
extends RefCounted

## The rainbow sheen on a holo card: its frame, and the holo part of its picture. Every TextureRect that shows a
## card face sets
##   rect.material = CardFoil.material_for(rect.texture)
## The card is read from the texture's own path, so sleeves and other art get null.
## Shader: Scripts/Shaders/Card_Foil.gdshaderinc.
##
## Which part of the picture is foil comes from one mask sheet per set, built by Scripts/Utilities/card_foil_build.py:
## the background behind the Pokemon on most cards, the Pokemon itself on a Shining, all of it on a Star.

const SHADER := preload("res://Scripts/Shaders/Card_Foil.gdshader")
const MASKS := "res://Image_Assets/Card_Foil_Masks/"
const CARD_SIZE := Vector2(600, 825)

## Frame depth left, top, right, bottom on a 600 x 825 card, by set; sets not listed use the era's.
const SET_BORDERS := {
	"base3": Vector4(17, 17, 17, 17),
	"vs1": Vector4(74, 27, 25, 58),
	"ex1": Vector4(15, 15, 15, 47),
	"ex2": Vector4(15, 15, 15, 51),
	"ex3": Vector4(25, 23, 25, 62),
	"ex4": Vector4(14, 14, 13, 48),
	"ex6": Vector4(25, 24, 25, 24),
}
const ERA_BORDERS := {
	"base": Vector4(20, 20, 19, 19),
	"neo": Vector4(21, 21, 20, 21),
	"ecard": Vector4(61, 21, 20, 49),
	"ex": Vector4(14, 13, 13, 13),
}

static var _materials: Dictionary = {}   # texture path -> its material, null for a card with no foil
static var _index: Dictionary = {}       # set id -> {"window", "columns", "cards", "other_windows"} (Foil_Index.json)


## The foil for the card this texture shows, or null if it is not a holo card's face.
static func material_for(tex: Texture2D) -> ShaderMaterial:
	if tex == null or GameState.is_motion_reduced() or not tex.resource_path.begins_with(SceneCache.CARD_LIBRARY_DIR):
		return null
	var path := tex.resource_path
	if not _materials.has(path):
		var mat: ShaderMaterial = null
		if is_holo(GameDataManager.card(AssetLookup.card_id_from_image(path))):
			mat = ShaderMaterial.new()
			mat.shader = SHADER
			dress(mat, tex)
		_materials[path] = mat
	return _materials[path]


## Sets the foil uniforms on any material whose shader includes Card_Foil.gdshaderinc.
static func dress(mat: ShaderMaterial, tex: Texture2D) -> void:
	if tex == null or GameState.is_motion_reduced() or not tex.resource_path.begins_with(SceneCache.CARD_LIBRARY_DIR):
		return
	var card_id := AssetLookup.card_id_from_image(tex.resource_path)
	if not is_holo(GameDataManager.card(card_id)):
		return
	var set_id := card_id.get_slice("-", 0)
	mat.set_shader_parameter("border", SET_BORDERS.get(set_id, ERA_BORDERS.get(GameDataManager.set_era(set_id), Vector4.ZERO)))
	if _index.is_empty():
		_index = JSON.parse_string(FileAccess.get_file_as_string(MASKS + "Foil_Index.json"))
	var sheet: Dictionary = _index.get(set_id, {})
	var cell: int = sheet.get("cards", []).find(card_id)
	if cell == -1:
		return
	var columns := int(sheet["columns"])
	var rows := ceili(float(sheet["cards"].size()) / columns)
	var window: Array = sheet["other_windows"].get(card_id, sheet["window"])
	mat.set_shader_parameter("foil_mask", load(MASKS + set_id + ".png"))
	mat.set_shader_parameter("foil_window", Vector4(window[0] / CARD_SIZE.x, window[1] / CARD_SIZE.y,
			window[2] / CARD_SIZE.x, window[3] / CARD_SIZE.y))
	mat.set_shader_parameter("foil_cell", Vector4(float(cell % columns) / columns, float(cell / columns) / rows,
			1.0 / columns, 1.0 / rows))


static func is_holo(card: Dictionary) -> bool:
	var rarity := String(card.get("rarity", ""))
	return "Holo" in rarity or rarity == "Rare Shining" or rarity == "Rare Secret"
