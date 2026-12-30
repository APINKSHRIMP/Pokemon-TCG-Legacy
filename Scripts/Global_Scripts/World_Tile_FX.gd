extends RefCounted
## WORLD TILE FX -- which tiles on each map sheet sway in the wind, ripple like sea, sparkle like a
## sunny pond or shimmer like windswept grass.
##
## Time_Of_Day_Grade.gd turns each sheet's list into a tiny lookup texture (one pixel per atlas
## tile) and hands it to World_Time_Grade.gdshader, which does the actual movement.
##
## Adding tiles: find the tile's atlas column/row (Godot's TileSet editor shows it, or count 16px
## squares in the sheet) and add a line below.
##
## Used via preload (no class_name):
##   const WorldTileFX = preload("res://Scripts/Global_Scripts/World_Tile_FX.gd")

const FX_CANOPY := 1
const FX_BEND := 2
const FX_SEA := 3
const FX_POND := 4
const FX_GUST := 5
const FX_FRAMES := 7

const TILE := 16

# Every sheet built by Room_Builder/town_kit.py starts with the same tiles in the same places
# (town_kit.fx_lines() prints this list).
const TOWN_KIT := [
	["sea", 0, 0, 1, 1, 1],   # deep
	["sea", 2, 0, 3, 1, 0.75],   # mid
	["sea", 4, 0, 5, 1, 0.5],   # light
	["pond", 6, 0, 7, 1],   # pond
	["pond", 8, 0, 9, 1],   # pool
	["pond", 10, 0, 11, 1],   # lake
	["pond", 12, 0, 13, 1],   # tarn
	["pond", 14, 0, 15, 1],   # tarn_mid
	["pond", 16, 0, 17, 1],   # tarn_light
	["sea", 18, 0, 19, 1, 0.35],   # lagoon
	["sea", 20, 0, 21, 1, 0.5],   # shallows
	["sea", 22, 0, 23, 1, 0.75],   # reef
	["sea", 24, 0, 25, 1, 1],   # ocean
	["gust", 26, 0, 27, 1],   # grass
	["gust", 28, 0, 29, 1],   # meadow
	["gust", 30, 0, 31, 1],   # moss
	["gust", 32, 0, 33, 1],   # moss_dark
	["gust", 34, 0, 35, 1],   # jungle
	["gust", 36, 0, 37, 1],   # jungle_dark
	["canopy", 0, 2, 2, 4],   # round
	["canopy", 3, 2, 5, 4],   # round_dark
	["canopy", 6, 2, 9, 5],   # large
	["canopy", 10, 2, 13, 5],   # large_dark
	["canopy", 14, 2, 17, 5],   # pink
	["canopy", 18, 2, 21, 4],   # palm
	["canopy", 22, 2, 24, 4],   # bottle
	["canopy", 25, 2, 28, 4],   # cone
	["canopy", 29, 2, 31, 4],   # root
	["canopy", 32, 2, 35, 4],   # cloud
	["canopy", 36, 2, 39, 6],   # fir
	["canopy", 40, 2, 43, 6],   # fir_dark
	["canopy", 44, 2, 47, 6],   # shag
	["canopy", 48, 2, 51, 5],   # shag_dark
	["canopy", 52, 2, 55, 6],   # oak
	["canopy", 56, 2, 59, 6],   # oak_dark
	["canopy", 0, 7, 4, 11],   # plaza
	["canopy", 5, 7, 7, 9],   # olive
	["canopy", 8, 7, 10, 9],   # night
	["canopy", 11, 7, 13, 10],   # pear
	["canopy", 14, 7, 16, 9],   # small
	["canopy", 17, 7, 19, 9],   # small_dark
	["canopy", 20, 7, 22, 9],   # pink_small
	["canopy", 23, 7, 26, 10],   # blossom
	["canopy", 27, 7, 30, 11],   # silver_fir
	["canopy", 31, 7, 34, 11],   # silver_fir_dark
	["canopy", 35, 7, 38, 11],   # teal_fir
	["canopy", 39, 7, 42, 10],   # teal_shag
	["canopy", 43, 7, 45, 9],   # teal_round
	["canopy", 46, 7, 48, 9],   # silver_round
	["canopy", 49, 7, 52, 11],   # birch
	["canopy", 53, 7, 56, 10],   # snowy
	["canopy", 57, 7, 59, 9],   # snowy_small
	["canopy", 60, 7, 62, 11],   # palm_tall
	["canopy", 0, 12, 2, 15],   # palm_mid
	["canopy", 3, 12, 5, 14],   # palm_low
	["canopy", 6, 12, 8, 15],   # pine
	["canopy", 9, 12, 11, 15],   # pine_slim
	["canopy", 12, 12, 14, 15],   # pine_broad
	["canopy", 15, 12, 17, 15],   # pine_short
	["canopy", 18, 12, 20, 15],   # pine_tall
	["canopy", 21, 12, 23, 15],   # pine_wide
	["canopy", 24, 12, 26, 15],   # frost
	["canopy", 27, 12, 29, 15],   # frost_slim
	["canopy", 30, 12, 32, 15],   # frost_broad
	["canopy", 33, 12, 35, 15],   # frost_short
	["canopy", 36, 12, 38, 15],   # frost_tall
	["canopy", 39, 12, 41, 15],   # frost_wide
]

const SHEETS := {
	"res://Image_Assets/Map_Sheets/Image_Sheets/Celeste_Harbour.png": [
		# Trees
		["canopy", 0, 9, 2, 11],      # bushy round tree (left)
		["canopy", 3, 9, 5, 11],      # bushy round tree (right)
		["canopy", 0, 17, 3, 20],     # palm
		["canopy", 4, 17, 6, 19],     # round tree
		["canopy", 7, 18, 10, 20],    # big dark tree
		["canopy", 0, 21, 2, 23],     # round tree
		["canopy", 7, 23, 9, 25],     # palm 2
		["canopy", 19, 73, 24, 77],   # big plaza tree
		# Plants and flowers
		["bend_tiles", 7, 21, 9, 22], # sprouts
		["bend", 13, 30, 14, 30],     # round bush
		["bend_tiles", 15, 31, 15, 31],  # clover
		["bend_tiles", 11, 32, 11, 32],  # grass tuft
		["bend", 8, 32, 8, 33],       # sunflower
		["bend", 12, 34, 14, 36],     # sunflower row
		["bend_tiles", 20, 47, 20, 47],  # weeds
		["bend_tiles", 21, 32, 23, 32],  # flower clumps
		["bend", 20, 51, 27, 52],     # big puffy flowers (purple + pink)
		["bend", 46, 51, 49, 52],     # tall grass planter
		["bend_tiles", 42, 81, 42, 88],  # flower clumps column
		["bend_tiles", 52, 86, 52, 86],  # potted flowers
		# Sea (whole deep/shallow blocks incl. their edges), ponds
		# Last two numbers: how much the waves move here (1 = full), and at the block's rim -- the
		# rim is the next-lighter shade, so it matches the shade next door and the two blend.
		["sea_edge", 0, 34, 3, 37, 1.0, 0.75],   # darkest blue block incl. its rim...
		["sea", 1, 35, 2, 36, 1.0],              # ...open darkest water (overrides the line above)
		["sea_edge", 4, 34, 7, 37, 0.75, 0.5],   # medium blue block incl. its rim...
		["sea", 5, 35, 6, 36, 0.75],             # ...open medium water: 25% less movement
		["sea_edge", 24, 46, 25, 47, 0.5, 0.5],  # light blue by the sand: 50% less movement
		["sea_edge", 5, 63, 6, 64],   # deep ocean (fishing trip)
		["pond", 8, 54, 11, 57],      # pond
		["pond", 14, 58, 15, 59],     # pond with rock
		["pond", 14, 62, 15, 63],     # pond island
		["pond", 16, 50, 19, 53],     # big pond
		# Ground grass
		["gust", 16, 27, 17, 28],
		["gust", 28, 6, 29, 7],
		# Left still on purpose: flower box (55,17-18), berry bushes (48-49,33-34), baby
		# conifers (3-6,21-23 and 11-12,30-31), hedges, lily pads.
	],
	"res://Image_Assets/Map_Sheets/Image_Sheets/Verdant_Forest.png": [
		["canopy", 0, 0, 4, 6],       # forest trees (Light/Dark/Medium + Vines variants)
		["canopy", 5, 0, 9, 6],
		["canopy", 0, 7, 4, 13],
		["canopy", 5, 7, 10, 13],
		["canopy", 0, 14, 4, 20],
		["canopy", 5, 14, 10, 20],
		["canopy", 35, 16, 38, 20],   # spiky tree
		["bend_tiles", 56, 11, 56, 22],  # flower clumps column
		["sea_edge", 4, 22, 5, 23],   # sea
		["pond", 17, 5, 18, 6],       # river / lake water
		["gust", 20, 8, 21, 9],       # ground grass
		# Left still on purpose: flower box (28,21-22).
	],
	"res://Image_Assets/Map_Sheets/Image_Sheets/EX_Hub.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/EX_Airfield.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/EX_Camp.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/EX_Desert.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/EX_Space.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/EX_City.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/Holon_Mirage_Forest.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/Holon_Village.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/Holon_Lake.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/Holon_Crystal_Cave.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/Holon_Crystal_Island.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/Goldridge_Harbour.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/Goldridge_Mine.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/Goldridge_Ridge.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/Port_Silver.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/Port_Silver_Lake.png": TOWN_KIT,
	"res://Image_Assets/Map_Sheets/Image_Sheets/Southern_Island.png": TOWN_KIT,
}

## Blocks of tiles that play frames: sheet -> {picture, blocks: [[column, row, tiles across, tiles down, first column and row
## in the picture, pictures a second, how many]]}. Made by Utilities/Living_Maps/frames.py; drawn frames from anywhere else
## only need to take a strip's place in the picture.
const FRAMES_LIST := "res://Map_Data/Living/Frames.json"

static var _textures := {}   # sheet path -> ImageTexture (or null when the sheet has no FX)
static var _frames := {}


static func frames_of(sheet_path: String) -> Dictionary:
	if _frames.is_empty() and FileAccess.file_exists(FRAMES_LIST):
		_frames = JSON.parse_string(FileAccess.get_file_as_string(FRAMES_LIST))
	return _frames.get(sheet_path, {})


## The lookup texture for a sheet, or null if nothing on it is tagged. One pixel per atlas tile:
## r = effect id; g/b = sway weight at the tile's top/bottom edge (canopy/bend). The lower half is for tiles with frames.
static func texture_for(sheet: Texture2D) -> Texture2D:
	if sheet == null:
		return null
	var path := sheet.resource_path
	if _textures.has(path):
		return _textures[path]
	var tex: ImageTexture = null
	var framed := frames_of(path)
	if SHEETS.has(path) or not framed.is_empty():
		var cols := int(ceil(sheet.get_width() / float(TILE)))
		var rows := int(ceil(sheet.get_height() / float(TILE)))
		var img := Image.create(cols, rows * 2, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for entry: Array in SHEETS.get(path, []):
			_paint(img, entry)
		for block: Array in framed.get("blocks", []):
			_paint_frames(img, block, rows)
		tex = ImageTexture.create_from_image(img)
	_textures[path] = tex
	return tex


static func _paint_frames(img: Image, block: Array, rows: int) -> void:
	for y in int(block[3]):
		for x in int(block[2]):
			img.set_pixel(int(block[0]) + x, int(block[1]) + y, Color8(FX_FRAMES, int(block[4]), int(block[5]), int(block[2])))
			img.set_pixel(int(block[0]) + x, int(block[1]) + y + rows, Color8(x, y, roundi(float(block[6]) * 8.0), int(block[7])))


static func _paint(img: Image, entry: Array) -> void:
	var kind: String = entry[0]
	var x0: int = entry[1]
	var y0: int = entry[2]
	var x1: int = entry[3]
	var y1: int = entry[4]
	var h := float(y1 - y0 + 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height() / 2:
				continue
			var c := Color(0, 0, 0, 1.0 / 255.0)
			match kind:
				"canopy", "bend":
					c.r = (FX_CANOPY if kind == "canopy" else FX_BEND) / 255.0
					c.g = (y1 + 1 - y) / h   # sway weight at this tile's top edge
					c.b = (y1 - y) / h       # ... at its bottom edge (0 on the rect's bottom row)
				"bend_tiles":
					c.r = FX_BEND / 255.0
					c.g = 1.0
					c.b = 0.0
				"sea", "sea_edge":
					var k_in: float = entry[5] if entry.size() > 5 else 1.0
					var k_out: float = entry[6] if entry.size() > 6 else k_in
					c.r = FX_SEA / 255.0
					c.b = k_in    # wave movement for this shade
					c.a = k_out   # ... at the rim
					if kind == "sea":
						c.g = 1.0   # pattern may wrap inside the tile
					else:
						# Which sides are the block's outer rim: 1 top, 2 bottom, 4 left, 8 right.
						var rim := (1 if y == y0 else 0) | (2 if y == y1 else 0) 								| (4 if x == x0 else 0) | (8 if x == x1 else 0)
						c.g = rim / 255.0
				"pond", "glint":
					c.r = FX_POND / 255.0
				"gust":
					c.r = FX_GUST / 255.0
				_:
					push_warning("World_Tile_FX: unknown effect '%s'" % kind)
					continue
			img.set_pixel(x, y, c)
