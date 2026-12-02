extends RefCounted
## WORLD TILE FX -- which tiles on each map sheet sway in the wind, ripple like sea, sparkle like
## a sunny pond or shimmer like windswept grass. Effects are PER TILE (by atlas position), not per
## layer, so a mixed layer such as "Plants and Trees" still works: only the tagged tiles move.
##
## Time_Of_Day_Grade.gd turns each sheet's list into a tiny lookup texture (one pixel per atlas
## tile) and hands it to World_Time_Grade.gdshader, which does the actual movement. Every number
## that controls HOW MUCH things move lives in that shader (see its "TWEAKABLE" uniforms).
##
## Adding tiles: find the tile's atlas column/row (Godot's TileSet editor shows it, or count
## 16px squares in the sheet) and add a line below. Rect = [first col, first row, last col, last row],
## inclusive.
##   "canopy"     -- trees. The tree leans smoothly in the wind: the BOTTOM edge of the rect never
##                   moves and the top moves most, so give the rect the whole tree (trunk included).
##                   Leaves also get a soft light rustle as gusts pass.
##   "bend"       -- flowers / bushes / tall grass. Pixels bend inside the tile: the bottom of the
##                   rect stays put, the top sways. Side-by-side plants can share one rect.
##   "bend_tiles" -- like "bend" but every tile is its own little plant (a column of different
##                   flower tiles stacked in the sheet).
##   "sea"        -- open sea: wave crests roll north, the pattern ripples, sun glints on crests,
##                   lamp / lighthouse glints at night. Use "sea" only for open-water tiles whose
##                   edge pixels match every neighbour (the pattern wraps inside the tile), and
##                   "sea_edge" for anything else (block borders, unchecked sheets).
##                   Optional 6th/7th numbers: movement amount for that water shade (default 1.0)
##                   and, for "sea_edge", the amount at the rect's outer rim (faded in over the
##                   rim tiles) so a lighter shade next door meets it smoothly.
##   "pond"       -- fresh water: a very faint ripple plus sun glints on the blue pixels only
##                   (banks are skipped by colour). ("glint" is an old name for the same thing.)
##   "beach"      -- sand-edge tiles with shallow water painted in: waves run up the sand with a
##                   foam line and leave it darker and wet as they pull back.
##   "gust"       -- ground grass: soft bright patches of wind roll across it.
##
## Used via preload (no class_name):
##   const WorldTileFX = preload("res://Scripts/Global_Scripts/World_Tile_FX.gd")

const FX_CANOPY := 1
const FX_BEND := 2
const FX_SEA := 3
const FX_POND := 4
const FX_GUST := 5
const FX_BEACH := 6

const TILE := 16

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
		# Sea (whole deep/shallow blocks incl. their edges), ponds, beach surf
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
		["beach", 8, 46, 11, 46],     # sand island edges (shallow water painted in)
		["beach", 8, 49, 11, 49],
		["beach", 8, 47, 8, 48],
		["beach", 11, 47, 11, 48],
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
}

static var _textures := {}   # sheet path -> ImageTexture (or null when the sheet has no FX)


## The lookup texture for a sheet, or null if nothing on it is tagged. One pixel per atlas tile:
## r = effect id; g/b = sway weight at the tile's top/bottom edge (canopy/bend).
static func texture_for(sheet: Texture2D) -> Texture2D:
	if sheet == null:
		return null
	var path := sheet.resource_path
	if _textures.has(path):
		return _textures[path]
	var tex: ImageTexture = null
	if SHEETS.has(path):
		var cols := int(ceil(sheet.get_width() / float(TILE)))
		var rows := int(ceil(sheet.get_height() / float(TILE)))
		var img := Image.create(cols, rows, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for entry: Array in SHEETS[path]:
			_paint(img, entry)
		tex = ImageTexture.create_from_image(img)
	_textures[path] = tex
	return tex


static func _paint(img: Image, entry: Array) -> void:
	var kind: String = entry[0]
	var x0: int = entry[1]
	var y0: int = entry[2]
	var x1: int = entry[3]
	var y1: int = entry[4]
	var h := float(y1 - y0 + 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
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
				"beach":
					c.r = FX_BEACH / 255.0
				"gust":
					c.r = FX_GUST / 255.0
				_:
					push_warning("World_Tile_FX: unknown effect '%s'" % kind)
					continue
			img.set_pixel(x, y, c)
