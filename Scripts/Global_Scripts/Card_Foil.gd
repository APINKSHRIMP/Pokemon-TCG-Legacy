class_name CardFoil
extends RefCounted

## The rainbow sheen on a holo card's border. Every TextureRect that shows a card face sets
##   rect.material = CardFoil.material_for(rect.texture)
## The card is read from the texture's own path, so sleeves and other art get null.
## Shader: Scripts/Shaders/Card_Foil.gdshaderinc.

const SHADER := preload("res://Scripts/Shaders/Card_Foil.gdshader")

## Frame depth left, top, right, bottom on a 600 x 825 card, by set; sets not listed use the era's.
const SET_BORDERS := {
	"base3": Vector4(17, 17, 17, 17),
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

static var _by_path: Dictionary = {}     # texture path -> border
static var _by_border: Dictionary = {}   # border -> the one material every card with it shares


## The foil for the card this texture shows, or null if it is not a holo card's face.
static func material_for(tex: Texture2D) -> ShaderMaterial:
	if GameState.is_motion_reduced():
		return null
	var border := border_for(tex)
	if border == Vector4.ZERO:
		return null
	if not _by_border.has(border):
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("border", border)
		_by_border[border] = mat
	return _by_border[border]


## The `border` uniform for the card this texture shows; zero = no foil.
static func border_for(tex: Texture2D) -> Vector4:
	if tex == null or not tex.resource_path.begins_with(SceneCache.CARD_LIBRARY_DIR):
		return Vector4.ZERO
	var path := tex.resource_path
	if not _by_path.has(path):
		_by_path[path] = _card_border(AssetLookup.card_id_from_image(path))
	return _by_path[path]


static func is_holo(card: Dictionary) -> bool:
	var rarity := String(card.get("rarity", ""))
	return "Holo" in rarity or rarity == "Rare Shining" or rarity == "Rare Secret"


static func _card_border(card_id: String) -> Vector4:
	if not is_holo(GameDataManager.card(card_id)):
		return Vector4.ZERO
	var set_id := card_id.get_slice("-", 0)
	return SET_BORDERS.get(set_id, ERA_BORDERS.get(GameDataManager.set_era(set_id), Vector4.ZERO))
