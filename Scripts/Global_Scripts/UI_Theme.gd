extends Node

# ============================================================
# UITheme — the single source of truth for UI colour, type and metrics
# ============================================================
# Autoload.
#
# WHAT LIVES HERE
#   * THEMES        — one dictionary per look. Only "spectrum_night" is
#                     reachable today; the other three are parked so adding a
#                     theme picker later is a UI job, not a data job.
#   * TYPE          — the type scale (size / face / tracking / casing).
#   * METRICS       — bar heights, radii, paddings, animation timings.
#   * ENERGY_COLOUR — the one place hue carries data rather than decoration.
#
# WHAT DELIBERATELY DOES **NOT** LIVE HERE Sparkle particle palettes, per-NPC
# message-box colours and the deck builder's per-card-type breakdown colours.
#
# ── HOW TO READ A VALUE ──────────────────────────────────────
#   UITheme.col("accent")            -> Color
#   UITheme.font("button")           -> Font   (the face that role is set in)
#   UITheme.size("button")           -> int    (already scaled by ui_scale)
#   UITheme.tracking_px("button")    -> int    (letter-spacing, whole px)
#   UITheme.m("header_h")            -> float  (a metric, already scaled)
#
# ── THE ONE KNOB WORTH TURNING FIRST ─────────────────────────
# `ui_scale` multiplies every type size and every metric.
# ============================================================

signal theme_changed

# ─── Fonts ───────────────────────────────────────────────────────────────────
# It replaced Chakra Petch (display/UI) AND IBM Plex Mono (numbers, small caps
# labels), following the "Legacy UI Lab" mockup's Baloo 2 setting: display 800,
# body 500, numbers 700.
#
# The four files are static cuts of Google's Baloo2[wght] variable font (OFL,
# Baloo2-OFL.txt).
#
# NO FACE HERE HAS  δ ★ ♀ ♂ α β γ  — verified with fontTools.
const FONT_DIR := "res://UI_Themes/"

const FONT_UI_MEDIUM   := FONT_DIR + "Baloo2-Medium.ttf"      # weight 500 - body
const FONT_UI_SEMIBOLD := FONT_DIR + "Baloo2-SemiBold.ttf"    # weight 600 - attack names, subtitles
const FONT_UI_BOLD     := FONT_DIR + "Baloo2-ExtraBold.ttf"   # weight 800 - titles, names, buttons, labels
# The old mono slots.
const FONT_MONO        := FONT_DIR + "Baloo2-Bold.ttf"        # weight 700 - numbers
const FONT_MONO_MEDIUM := FONT_DIR + "Baloo2-Bold.ttf"        # weight 700 - numbers

# The only font on a stock Windows install carrying all seven missing glyphs.
const FONT_SYMBOL_FALLBACK := "C:/Windows/Fonts/seguisym.ttf"

# ─── Themes ──────────────────────────────────────────────────────────────────
# Adding a theme means adding a block here with EVERY key present. Values are
# deliberately not derived from one another: Spectrum has a light field, where
# the alpha-white panel/line/slot/chip tokens would vanish and locked-item
# silhouettes must not be inverted, so each theme states its own.
#
# ── THE BUTTON RULE ──────────────────────────────────────────
# Written down because the first pass invented button colours per theme and the
# result did not line up: Spectrum Night's primary was a dull magenta belonging
# to no other element, and its secondary was twice the strength of the same
# button on the boot splash.
#
# primary    A gradient from the theme's SIGNATURE stop down to its DEEP stop.
# Never a colour that appears nowhere else.
#
# secondary  A flat 10% tint of the FIELD's own polarity — white at 0.10 on a
# dark field, black at 0.10 on a light one — with a label that is NOT pure white.
#
#   The gradient-versus-flat difference is what keeps primary apart from the
#   `selected` variant, which is flat chrome_grad_b. Do not give primary a flat
#   fill or the two collapse into each other.
## Outside THEMES so the key contract does not move.
const SPLASH_MARK_OVERRIDES := {
	"pokeball":      [Color("C62828"), Color("E53935"), Color("F2F2F2"), Color("FFFFFF")],
	"red_blue": [Color("D81F26"), Color("FF3B3B"), Color("1B52F5"), Color("2F78FF")],
	"silver_gold":   [Color("8C9AB2"), Color("DCE4F0"), Color("D99A1C"), Color("FFD257")],
}

const THEMES := {
	# Ids are the bare look name.
	#
	# It feeds the splash mark, the selection ring, the selected button, the VS band
	# and the message box.

	"gengar": {

		# Chrome — the header and footer bars
		"chrome_grad_a":      Color("6836B4"),
		"chrome_grad_b":      Color("BA1970"),
		"chrome_grad_c":      Color("AC400E"),
		"chrome_fg":          Color("FFFFFF"),
		# Field — the play area / content background
		"field":              Color("140E20"),
		"field_glow_top":     Color(0.910, 0.271, 0.608, 0.153),
		"field_glow_bottom":  Color(0.961, 0.475, 0.231, 0.136),
		"field_glow_left":    Color("1F1436"),
		"field_glow_right":   Color("31122B"),
		"field_fg":           Color("F4EDFA"),
		"field_mute":         Color("A493C4"),

		# Surfaces and lines
		"panel":              Color(1.000, 1.000, 1.000, 0.065),
		"line":               Color(1.000, 1.000, 1.000, 0.140),
		"slot":               Color(1.000, 1.000, 1.000, 0.160),
		"slot_fill":          Color(1.000, 1.000, 1.000, 0.060),
		"chip_bg":            Color(0.078, 0.047, 0.133, 0.620),
		"chip_line":          Color(1.000, 1.000, 1.000, 0.180),
		"chip_fg":            Color("E7DCF5"),

		# Accents and semantics
		"accent":             Color("FF7FC4"),
		"accent_2":           Color("FFA45C"),
		"good":               Color("67D79B"),
		"danger":             Color("EF6065"),
		"warn":               Color("EFC44F"),

		# Status conditions
		"status_psn":         Color("C93A9B"),
		"status_cnf":         Color("E07A2E"),
		"status_par":         Color("D8A82A"),
		"status_asl":         Color("6E7BC4"),
		"status_brn":         Color("E2603A"),

		# Buttons
		"btn_primary_top":    Color("E8459B"),
		"btn_primary_bot":    Color("7B3FD4"),
		"btn_primary_fg":     Color("FFFFFF"),
		"btn_secondary":      Color(1.000, 1.000, 1.000, 0.200),
		"btn_secondary_fg":   Color("D9CBEC"),
		"btn_edge":           Color(0.000, 0.000, 0.000, 0.300),

		# Locked collection tiles
		"silhouette_invert":  false,
		"silhouette_alpha":   0.34,
	},

	"code": {

		# Chrome — the header and footer bars
		"chrome_grad_a":      Color("3E43A6"),
		"chrome_grad_b":      Color("016A65"),
		"chrome_grad_c":      Color("10854E"),
		"chrome_fg":          Color("FFFFFF"),
		# Field — the play area / content background
		"field":              Color("05080D"),
		"field_glow_top":     Color(0.180, 0.850, 0.450, 0.128),
		"field_glow_bottom":  Color(0.000, 0.898, 0.831, 0.136),
		"field_glow_left":    Color("081618"),
		"field_glow_right":   Color("0C1611"),
		"field_fg":           Color("DFF7F5"),
		"field_mute":         Color("7FA6B2"),

		# Surfaces and lines
		"panel":              Color(1.000, 1.000, 1.000, 0.065),
		"line":               Color(1.000, 1.000, 1.000, 0.140),
		"slot":               Color(1.000, 1.000, 1.000, 0.160),
		"slot_fill":          Color(1.000, 1.000, 1.000, 0.060),
		"chip_bg":            Color(0.024, 0.035, 0.059, 0.620),
		"chip_line":          Color(1.000, 1.000, 1.000, 0.180),
		"chip_fg":            Color("9BEDE6"),

		# Accents and semantics
		"accent":             Color("00E5D4"),
		"accent_2":           Color("4FE38C"),
		"good":               Color("67D79B"),
		"danger":             Color("EF6065"),
		"warn":               Color("EFC44F"),

		# Status conditions
		"status_psn":         Color("C93A9B"),
		"status_cnf":         Color("E07A2E"),
		"status_par":         Color("D8A82A"),
		"status_asl":         Color("6E7BC4"),
		"status_brn":         Color("E2603A"),

		# Buttons
		"btn_primary_top":    Color("00E5D4"),
		"btn_primary_bot":    Color("007F76"),
		"btn_primary_fg":     Color("0D0D12"),
		"btn_secondary":      Color(1.000, 1.000, 1.000, 0.200),
		"btn_secondary_fg":   Color("9BEDE6"),
		"btn_edge":           Color(0.000, 0.000, 0.000, 0.300),

		# Locked collection tiles
		"silhouette_invert":  false,
		"silhouette_alpha":   0.34,
	},

	"umbreon": {

		# Chrome — the header and footer bars
		"chrome_grad_a":      Color("262A30"),
		"chrome_grad_b":      Color("31353C"),
		"chrome_grad_c":      Color("7D5F12"),
		"chrome_fg":          Color("FFFFFF"),
		# Field — the play area / content background
		"field":              Color("111214"),
		"field_glow_top":     Color(0.560, 0.580, 0.610, 0.085),
		"field_glow_bottom":  Color(0.784, 0.635, 0.290, 0.128),
		"field_glow_left":    Color("191B1F"),
		"field_glow_right":   Color("1D1916"),
		"field_fg":           Color("F1EADB"),
		"field_mute":         Color("9A9382"),

		# Surfaces and lines
		"panel":              Color(1.000, 1.000, 1.000, 0.065),
		"line":               Color(1.000, 1.000, 1.000, 0.140),
		"slot":               Color(1.000, 1.000, 1.000, 0.160),
		"slot_fill":          Color(1.000, 1.000, 1.000, 0.060),
		"chip_bg":            Color(0.047, 0.059, 0.078, 0.620),
		"chip_line":          Color(1.000, 1.000, 1.000, 0.180),
		"chip_fg":            Color("E8DCC0"),

		# Accents and semantics
		"accent":             Color("C8A24A"),
		"accent_2":           Color("A9AFB8"),
		"good":               Color("67D79B"),
		"danger":             Color("EF6065"),
		"warn":               Color("EFC44F"),

		# Status conditions
		"status_psn":         Color("C93A9B"),
		"status_cnf":         Color("E07A2E"),
		"status_par":         Color("D8A82A"),
		"status_asl":         Color("6E7BC4"),
		"status_brn":         Color("E2603A"),

		# Buttons
		"btn_primary_top":    Color("C8A24A"),
		"btn_primary_bot":    Color("846828"),
		"btn_primary_fg":     Color("0D0D12"),
		"btn_secondary":      Color(1.000, 1.000, 1.000, 0.200),
		"btn_secondary_fg":   Color("D8CDB4"),
		"btn_edge":           Color(0.000, 0.000, 0.000, 0.300),

		# Locked collection tiles
		"silhouette_invert":  false,
		"silhouette_alpha":   0.34,
	},

	"sharpedo": {

		# Chrome — the header and footer bars
		"chrome_grad_a":      Color("1F3C77"),
		"chrome_grad_b":      Color("214D96"),
		"chrome_grad_c":      Color("B5891E"),
		"chrome_fg":          Color("FFFFFF"),
		# Field — the play area / content background
		"field":              Color("12161E"),
		"field_glow_top":     Color(0.498, 0.659, 0.878, 0.128),
		"field_glow_bottom":  Color(0.900, 0.750, 0.250, 0.145),
		"field_glow_left":    Color("0F1727"),
		"field_glow_right":   Color("1F1A0F"),
		"field_fg":           Color("F2F4F7"),
		"field_mute":         Color("A3AEC2"),

		# Surfaces and lines
		"panel":              Color(1.000, 1.000, 1.000, 0.065),
		"line":               Color(1.000, 1.000, 1.000, 0.140),
		"slot":               Color(1.000, 1.000, 1.000, 0.160),
		"slot_fill":          Color(1.000, 1.000, 1.000, 0.060),
		"chip_bg":            Color(0.051, 0.067, 0.086, 0.620),
		"chip_line":          Color(1.000, 1.000, 1.000, 0.180),
		"chip_fg":            Color("D8DEE8"),

		# Accents and semantics
		"accent":             Color("E8C04A"),
		"accent_2":           Color("7FA8E0"),
		"good":               Color("67D79B"),
		"danger":             Color("EF6065"),
		"warn":               Color("EFC44F"),

		# Status conditions
		"status_psn":         Color("C93A9B"),
		"status_cnf":         Color("E07A2E"),
		"status_par":         Color("D8A82A"),
		"status_asl":         Color("6E7BC4"),
		"status_brn":         Color("E2603A"),

		# Buttons
		"btn_primary_top":    Color("E0B23C"),
		"btn_primary_bot":    Color("8A6418"),
		"btn_primary_fg":     Color("0D0D12"),
		"btn_secondary":      Color(1.000, 1.000, 1.000, 0.200),
		"btn_secondary_fg":   Color("CED4DE"),
		"btn_edge":           Color(0.000, 0.000, 0.000, 0.300),

		# Locked collection tiles
		"silhouette_invert":  false,
		"silhouette_alpha":   0.34,
	},

	"charizard_x": {

		# Chrome — the header and footer bars
		"chrome_grad_a":      Color("262A30"),
		"chrome_grad_b":      Color("31353C"),
		"chrome_grad_c":      Color("214D96"),
		"chrome_fg":          Color("FFFFFF"),
		# Field — the play area / content background
		"field":              Color("111214"),
		"field_glow_top":     Color(0.560, 0.580, 0.610, 0.085),
		"field_glow_bottom":  Color(0.129, 0.302, 0.588, 0.128),
		"field_glow_left":    Color("191B1F"),
		"field_glow_right":   Color("1D1916"),
		"field_fg":           Color("F1EADB"),
		"field_mute":         Color("9A9382"),

		# Surfaces and lines
		"panel":              Color(1.000, 1.000, 1.000, 0.065),
		"line":               Color(1.000, 1.000, 1.000, 0.140),
		"slot":               Color(1.000, 1.000, 1.000, 0.160),
		"slot_fill":          Color(1.000, 1.000, 1.000, 0.060),
		"chip_bg":            Color(0.047, 0.059, 0.078, 0.620),
		"chip_line":          Color(1.000, 1.000, 1.000, 0.180),
		"chip_fg":            Color("E8DCC0"),

		# Accents and semantics
		"accent":             Color("7FA8E0"),
		"accent_2":           Color("A9AFB8"),
		"good":               Color("67D79B"),
		"danger":             Color("EF6065"),
		"warn":               Color("EFC44F"),

		# Status conditions
		"status_psn":         Color("C93A9B"),
		"status_cnf":         Color("E07A2E"),
		"status_par":         Color("D8A82A"),
		"status_asl":         Color("6E7BC4"),
		"status_brn":         Color("E2603A"),

		# Buttons
		"btn_primary_top":    Color("214D96"),
		"btn_primary_bot":    Color("1F3C77"),
		"btn_primary_fg":     Color("FFFFFF"),
		"btn_secondary":      Color(1.000, 1.000, 1.000, 0.200),
		"btn_secondary_fg":   Color("D8CDB4"),
		"btn_edge":           Color(0.000, 0.000, 0.000, 0.300),

		# Locked collection tiles
		"silhouette_invert":  false,
		"silhouette_alpha":   0.34,
	},

	"ceruledge": {

		# Chrome — the header and footer bars
		"chrome_grad_a":      Color("1F3C77"),
		"chrome_grad_b":      Color("214D96"),
		"chrome_grad_c":      Color("4E2887"),
		"chrome_fg":          Color("FFFFFF"),
		# Field — the play area / content background
		"field":              Color("12161E"),
		"field_glow_top":     Color(0.498, 0.659, 0.878, 0.128),
		"field_glow_bottom":  Color(0.306, 0.157, 0.529, 0.145),
		"field_glow_left":    Color("0F1727"),
		"field_glow_right":   Color("1F1A0F"),
		"field_fg":           Color("F2F4F7"),
		"field_mute":         Color("A3AEC2"),

		# Surfaces and lines
		"panel":              Color(1.000, 1.000, 1.000, 0.065),
		"line":               Color(1.000, 1.000, 1.000, 0.140),
		"slot":               Color(1.000, 1.000, 1.000, 0.160),
		"slot_fill":          Color(1.000, 1.000, 1.000, 0.060),
		"chip_bg":            Color(0.051, 0.067, 0.086, 0.620),
		"chip_line":          Color(1.000, 1.000, 1.000, 0.180),
		"chip_fg":            Color("D8DEE8"),

		# Accents and semantics
		"accent":             Color("4E2887"),
		"accent_2":           Color("7FA8E0"),
		"good":               Color("67D79B"),
		"danger":             Color("EF6065"),
		"warn":               Color("EFC44F"),

		# Status conditions
		"status_psn":         Color("C93A9B"),
		"status_cnf":         Color("E07A2E"),
		"status_par":         Color("D8A82A"),
		"status_asl":         Color("6E7BC4"),
		"status_brn":         Color("E2603A"),

		# Buttons
		"btn_primary_top":    Color("4E2887"),
		"btn_primary_bot":    Color("30184F"),
		"btn_primary_fg":     Color("FFFFFF"),
		"btn_secondary":      Color(1.000, 1.000, 1.000, 0.200),
		"btn_secondary_fg":   Color("CED4DE"),
		"btn_edge":           Color(0.000, 0.000, 0.000, 0.300),

		# Locked collection tiles
		"silhouette_invert":  false,
		"silhouette_alpha":   0.34,
	},

	"pokeball": {

		# Chrome — the header and footer bars
		"chrome_grad_a":      Color("C4C4C8"),
		"chrome_grad_b":      Color("F2F2F2"),
		"chrome_grad_c":      Color("D32F2F"),
		"chrome_fg":          Color("FFFFFF"),
		# Field — the play area / content background
		"field":              Color("0E0E10"),
		"field_glow_top":     Color(0.827, 0.184, 0.184, 0.130),
		"field_glow_bottom":  Color(0.950, 0.950, 0.950, 0.060),
		"field_glow_left":    Color("151517"),
		"field_glow_right":   Color("1A1313"),
		"field_fg":           Color("F2F2F2"),
		"field_mute":         Color("A8A8AC"),

		# Surfaces and lines
		"panel":              Color(1.000, 1.000, 1.000, 0.065),
		"line":               Color(1.000, 1.000, 1.000, 0.140),
		"slot":               Color(1.000, 1.000, 1.000, 0.160),
		"slot_fill":          Color(1.000, 1.000, 1.000, 0.060),
		"chip_bg":            Color(0.051, 0.067, 0.086, 0.620),
		"chip_line":          Color(1.000, 1.000, 1.000, 0.180),
		"chip_fg":            Color("E6E6E6"),

		# Accents and semantics
		"accent":             Color("F2F2F2"),
		"accent_2":           Color("E53935"),
		"good":               Color("67D79B"),
		"danger":             Color("EF6065"),
		"warn":               Color("EFC44F"),

		# Status conditions
		"status_psn":         Color("C93A9B"),
		"status_cnf":         Color("E07A2E"),
		"status_par":         Color("D8A82A"),
		"status_asl":         Color("6E7BC4"),
		"status_brn":         Color("E2603A"),

		# Buttons
		"btn_primary_top":    Color("F2F2F2"),
		"btn_primary_bot":    Color("C4C4C8"),
		"btn_primary_fg":     Color("1A1A1A"),
		"btn_secondary":      Color(1.000, 1.000, 1.000, 0.200),
		"btn_secondary_fg":   Color("CED4DE"),
		"btn_edge":           Color(0.000, 0.000, 0.000, 0.300),

		# Locked collection tiles
		"silhouette_invert":  false,
		"silhouette_alpha":   0.34,
	},

	"red_blue": {

		# Chrome — the header and footer bars
		"chrome_grad_a":      Color("1B52F5"),
		"chrome_grad_b":      Color("2F78FF"),
		"chrome_grad_c":      Color("FF3B3B"),
		"chrome_fg":          Color("FFFFFF"),
		# Field — the play area / content background
		"field":              Color("0A0C14"),
		"field_glow_top":     Color(0.120, 0.360, 1.000, 0.170),
		"field_glow_bottom":  Color(1.000, 0.160, 0.180, 0.110),
		"field_glow_left":    Color("210E12"),
		"field_glow_right":   Color("0C1428"),
		"field_fg":           Color("F2F2F2"),
		"field_mute":         Color("9DA9C4"),

		# Surfaces and lines
		"panel":              Color(1.000, 1.000, 1.000, 0.065),
		"line":               Color(1.000, 1.000, 1.000, 0.140),
		"slot":               Color(1.000, 1.000, 1.000, 0.160),
		"slot_fill":          Color(1.000, 1.000, 1.000, 0.060),
		"chip_bg":            Color(0.051, 0.067, 0.086, 0.620),
		"chip_line":          Color(1.000, 1.000, 1.000, 0.180),
		"chip_fg":            Color("E2E4EA"),

		# Accents and semantics
		"accent":             Color("5C9DFF"),
		"accent_2":           Color("FF3636"),
		"good":               Color("3ADB88"),
		"danger":             Color("FF4A52"),
		"warn":               Color("FFC22E"),

		# Status conditions
		"status_psn":         Color("D62BA3"),
		"status_cnf":         Color("F0761A"),
		"status_par":         Color("E8AE14"),
		"status_asl":         Color("5A6EDB"),
		"status_brn":         Color("F2521F"),

		# Buttons
		"btn_primary_top":    Color("2F6BE8"),
		"btn_primary_bot":    Color("1747B0"),
		"btn_primary_fg":     Color("FFFFFF"),
		"btn_secondary":      Color(1.000, 1.000, 1.000, 0.200),
		"btn_secondary_fg":   Color("C8D3EA"),
		"btn_edge":           Color(0.000, 0.000, 0.000, 0.300),

		# Locked collection tiles
		"silhouette_invert":  false,
		"silhouette_alpha":   0.34,
	},

	"silver_gold": {

		# Chrome — the header and footer bars
		"chrome_grad_a":      Color("8C9AB2"),
		"chrome_grad_b":      Color("C9D3E2"),
		"chrome_grad_c":      Color("F0B92E"),
		"chrome_fg":          Color("14161D"),
		# Field — the play area / content background
		"field":              Color("0B0C10"),
		"field_glow_top":     Color(0.780, 0.840, 0.940, 0.120),
		"field_glow_bottom":  Color(0.950, 0.700, 0.140, 0.120),
		"field_glow_left":    Color("1F180A"),
		"field_glow_right":   Color("151A24"),
		"field_fg":           Color("F2F2F2"),
		"field_mute":         Color("A9B0BE"),

		# Surfaces and lines
		"panel":              Color(1.000, 1.000, 1.000, 0.065),
		"line":               Color(1.000, 1.000, 1.000, 0.140),
		"slot":               Color(1.000, 1.000, 1.000, 0.160),
		"slot_fill":          Color(1.000, 1.000, 1.000, 0.060),
		"chip_bg":            Color(0.051, 0.067, 0.086, 0.620),
		"chip_line":          Color(1.000, 1.000, 1.000, 0.180),
		"chip_fg":            Color("E2E4EA"),

		# Accents and semantics
		"accent":             Color("C3CEE0"),
		"accent_2":           Color("F2BE3C"),
		"good":               Color("3ADB88"),
		"danger":             Color("FF4A52"),
		"warn":               Color("FFC22E"),

		# Status conditions
		"status_psn":         Color("D62BA3"),
		"status_cnf":         Color("F0761A"),
		"status_par":         Color("E8AE14"),
		"status_asl":         Color("5A6EDB"),
		"status_brn":         Color("F2521F"),

		# Buttons
		"btn_primary_top":    Color("C9D3E2"),
		"btn_primary_bot":    Color("8C9AB2"),
		"btn_primary_fg":     Color("14161D"),
		"btn_secondary":      Color(1.000, 1.000, 1.000, 0.200),
		"btn_secondary_fg":   Color("D5DAE4"),
		"btn_edge":           Color(0.000, 0.000, 0.000, 0.300),

		# Locked collection tiles
		"silhouette_invert":  false,
		"silhouette_alpha":   0.34,
	},
}

# sunset_dark is the look the game shipped in, under its old name spectrum_night.
const DEFAULT_THEME := "red_blue"
## What Options offers, once SILVER_GOLD_FLAG is up. The rest are kept but can't be chosen.
const PICKER_THEMES := ["red_blue", "silver_gold"]
const SILVER_GOLD := "silver_gold"
const SILVER_GOLD_FLAG := "silver_gold_theme"

# ─── Display names ───────────────────────────────────────────────────────────
# Only where title-casing the id would read badly.
const THEME_NAMES := {"red_blue": "Red and Blue", "silver_gold": "Silver and Gold"}

# ─── Energy type colours ─────────────────────────────────────────────────────
# Used for attack cost pips, the deck builder's energy tiles and the card
# search type chips. This is the ONE place in the UI where hue carries data, so
# these sit outside the theme dictionary — they must not shift when the theme
# does.
const ENERGY_COLOUR := {
	"Grass":     Color("4E9B4E"),
	"Fire":      Color("D2453B"),
	"Water":     Color("3B7FBE"),
	"Lightning": Color("D8A82A"),
	"Psychic":   Color("8B5AA8"),
	"Fighting":  Color("C4622F"),
	"Colorless": Color("D5CFC2"),
	"Darkness":  Color("3A3F4A"),
	"Metal":     Color("9AA5B2"),
}
const ENERGY_FG_DARK := ["Colorless", "Metal"]

# ─── Battle framing and dialogue chrome ──────────────────────────────────────
# The intro / win / loss / best-of-three screens and the message box.
#
# These sit OUTSIDE the theme dictionary for the same reason ENERGY_COLOUR does:
# hue carries meaning here rather than decoration.
#
# A "*_grad" entry is always THREE stops read left to right, and the same three
# feed both a band and the badge ring beside it — that pairing is what makes the
# ring read as part of the frame rather than an ornament dropped on top of it.
const BATTLE := {
	# Band + ring gradients, one set per screen.
	"band_intro_grad": [Color("7B3FD4"), Color("E8459B"), Color("F5793B")],
	"band_win_grad":   [Color("0FB8A6"), Color("2FCB63"), Color("C3E62E")],
	"band_loss_grad":  [Color("FF3D7F"), Color("DC1F32"), Color("FF6B2C")],

	# The word inside the badge, filled left to right with its own three stops.
	"vs_text_grad":   [Color("C79BFF"), Color("FF9BD6"), Color("FFC08A")],
	"win_text_grad":  [Color("3FE0C4"), Color("6BE87A"), Color("D8F04A")],
	"loss_text_grad": [Color("FF74A6"), Color("F2495A"), Color("FF9350")],

	# Best-of-three filled chips: the disc under the "Win" / "Loss" label.
	"disc_win_grad":  [Color("17A793"), Color("209F4C"), Color("6E9E12")],
	"disc_loss_grad": [Color("D02F68"), Color("B3182A"), Color("D1541F")],
	"disc_sheen":     Color(1.0, 1.0, 1.0, 0.22),

	# Per-side accents.
	"side_player":   Color("C79BFF"),
	"side_opponent": Color("FFA45C"),

	# Prize count under the intro badge, and the currency glyph in the rewards.
	"prize_gold": Color("FFD98A"),

	# Badge well — the dark disc the ring is drawn around.
	"badge_well": Color(0.047, 0.031, 0.078, 0.55),   # 0C0814 @55%

	# Sprite drop shadow, and the empty best-of-three ring's opacity.
	"sprite_shadow": Color(0.0, 0.0, 0.0, 0.55),
	"empty_ring_alpha": 0.45,
}


# The shop cash pill.
const CASH_PILL := {
	"top": Color("F7C455"),
	"bot": Color("E8952F"),
	"fg":  Color("3A2410"),
}

# ─── Boot splash ─────────────────────────────────────────────────────────────
# The splash is the one screen with no chrome bars, no panels and its own type
# scale, so its handful of colours live here rather than being invented at the
# call site.
#
# The only things genuinely its own are the mark's four gradient stops and the
# rule's near colour, plus the save select's blue New Game face below.

## The save select's New Game face — fixed, not themed (see splash_col).
const NEW_GAME_BLUE := Color("3F7FD6")

const SPLASH := {
	# The mark.
	"mark_upper_a": Color("7B3FD4"),
	"mark_upper_b": Color("E8459B"),
	"mark_lower_a": Color("E8459B"),
	"mark_lower_b": Color("F5793B"),

	# The rule.
	"rule_near":  Color("FF6FBE"),
	"rule_mid_l": Color(0.910, 0.271, 0.608, 0.35),   # E8459B @35%
	"rule_mid_r": Color(0.961, 0.475, 0.231, 0.35),   # F5793B @35%

	# The wordmark.
	"wordmark": Color("FFFFFF"),
	"tcg":      Color("F0E4FA"),

	# New Game's face and label.
	#
	# These are now EXACTLY btn_secondary and btn_secondary_fg.
	"new_game_top": Color(1.0, 1.0, 1.0, 0.10),
	"new_game_bot": Color(1.0, 1.0, 1.0, 0.10),
	"new_game_fg":  Color("D9CBEC"),

	# Hover and press, composited OVER a face.
	"btn_hover": Color(1.0, 1.0, 1.0, 0.10),
	"btn_press": Color(0.0, 0.0, 0.0, 0.18),

	# The hand-off fade.
	"fade": Color("000000"),
}

# ─── Type scale ──────────────────────────────────────────────────────────────
# Sizes are px at 1920x1080 before ui_scale.
#
# THE CASING RULE: uppercase is for labels, buttons, titles and Pokemon names
# only. That is the whole point of leaving Kenney behind, so do not reintroduce
# to_upper() on body text.
## Titles, names and buttons are Normal case (shown as written); small labels are
## Sentence case in the display face.
const TYPE := {
	"title":         { "size": 29.0,  "face": FONT_UI_BOLD,     "track": 0.0,  "upper": false },
	"subtitle":      { "size": 18.0,  "face": FONT_UI_SEMIBOLD, "track": 0.0,  "upper": false },
	"name":          { "size": 19.0,  "face": FONT_UI_BOLD,     "track": 0.0,  "upper": false },
	"button":        { "size": 17.0,  "face": FONT_UI_BOLD,     "track": 0.0,  "upper": false },
	"chip":          { "size": 17.0,  "face": FONT_UI_BOLD,     "track": 0.0,  "upper": false },
	"attack_name":   { "size": 16.0,  "face": FONT_UI_SEMIBOLD, "track": 0.0,  "upper": false },
	"attack_damage": { "size": 19.0,  "face": FONT_MONO_MEDIUM, "track": 0.0,  "upper": false },
	"hp":            { "size": 17.0,  "face": FONT_MONO_MEDIUM, "track": 0.0,  "upper": false },
	"small_label":   { "size": 16.0,  "face": FONT_UI_BOLD,     "track": 0.01, "upper": false },
	"body":          { "size": 22.0,  "face": FONT_UI_MEDIUM,   "track": 0.0,  "upper": false },
}

# ─── Metrics ─────────────────────────────────────────────────────────────────
# Every value is px at 1920x1080 before ui_scale.
const METRICS := {
	# Chrome bars
	"header_h":          92.0,    # standard, every screen
	"header_tall_h":     140.0,   # title + subtitle; target-selection screens only
	"footer_slim_h":     92.0,    # every screen EXCEPT the match board
	"footer_match_h":    162.0,   # the match board only — it holds the hand

	# Radii
	"corner_radius":     11.0,    # chips, small styleboxes
	# Build_UI_Themes derives its TEX_MARGIN from this — re-run it after a change.
	# 11, matching the chip radius.
	"btn_radius":        11.0,
	"panel_radius":      15.0,
	"slot_radius":       7.0,

	# Button 10% off the BUTTON, not off the padding: a button is pad_v twice
	# plus a ~22px line box, so ~48px, and 10% of that is 4.8px split between
	# the two pads.
	"btn_pad_v":         10.6,
	"btn_pad_h":         29.0,
	"btn_edge_h":        5.0,     # the single inset bottom edge
	"btn_hover_lift":    0.06,    # fill lightened by this much on hover

	# Chip
	"chip_pad_v":        6.0,
	"chip_pad_h":        14.0,

	# Empty slot
	"slot_outline":      3.0,

	# Meter — fractional progress only.
	"meter_h":           12.0,
	"meter_radius":      6.0,

	# Damage counters — ONE block per 10 HP, never a continuous bar, because attacks
	# and effects key off counter counts.
	"dmg_active_w":      20.0,
	"dmg_active_h":      27.0,
	"dmg_active_gap":    4.0,
	"dmg_bench_w":       6.912,
	"dmg_bench_h":       11.52,
	"dmg_bench_gap":     2.16,
	"dmg_bench_drop":    22.0,    # below the card, centred

	# Layout
	"field_pad_v":       21.0,
	"field_pad_h":       29.0,
}

# ─── Selection feedback ──────────────────────────────────────────────────────
# The grow/shrink is how selection reads everywhere in this game and does not
# change.
const SEL_SCALE_CARD  := 1.06
const SEL_SCALE_TILE  := 1.14
const SEL_SCALE_TIME  := 0.15    # seconds, ease-out
const SEL_RING_PX     := 4.0     # ring thickness
const SEL_RING_PERIOD := 3.0     # seconds per revolution

# ─── Split rings (were chevrons) ─────────────────────────────────────────────
# Geometry is the mockup's, drawn by Scripts/Shaders/Split_Rings.gdshaderinc. Shared by
# every theme; colour is RING_FIELD_COLOR (never theme-driven). The field drifts LEFT at 5.83 px/s.
const RING_FIELD_CELL     := Vector2(150.0, 130.0)   # px between ring centres; odd rows shifted half a cell
const RING_FIELD_DIAMETER := 38.0
const RING_SPIN_PERIOD    := 5.0      # seconds per turn
## The field rings' colour on every screen and every theme (never theme-driven).
const RING_FIELD_COLOR    := Color(1.0, 1.0, 1.0, 0.04)
const PATTERN_FIELD_SPEED := 81.65 / 14.0   # 5.83 px/s, drifts LEFT (the old chevron field speed)


# ─── State ───────────────────────────────────────────────────────────────────

var current: String = DEFAULT_THEME

# Multiplies every type size and every metric.
var ui_scale: float = 1.0

# Cache so a screen rebuilding 200 labels does not reload the same .ttf 200
# times.
var _font_cache: Dictionary = {}

# ─── Colour ──────────────────────────────────────────────────────────────────

## The theme colour for `key`.
func col(key: String) -> Color:
	var block: Dictionary = THEMES[current]
	if not block.has(key):
		push_warning("UITheme: no colour '%s' in theme '%s'" % [key, current])
		return Color.MAGENTA
	return block[key]


## A theme colour with its alpha replaced.
func col_a(key: String, alpha: float) -> Color:
	var c := col(key)
	c.a = alpha
	return c


## Non-colour theme values (silhouette_invert, silhouette_alpha).
func flag(key: String) -> Variant:
	return THEMES[current].get(key, null)


# ─── Derived colours ─────────────────────────────────────────────────────────
# These two are STATIC so Build_UI_Themes.gd can call them on the loaded script
# object. Autoloads do not exist in a `--script` run, but static functions on a
# loaded class do, and the baked button art has to agree with the runtime about
# these exactly or a selected button will not match a selected chip beside it.

## Relative luminance, the WCAG definition.
static func luminance(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


## THE selection colour for a theme block — the one "this is on" fill.
##
## Normally chrome_grad_b, the header gradient's middle stop, so a selected button
## matches the bar above it.
##
## This is why a theme does not need a 39th token for selection. Do not add one
## without also updating Docs/THEME_TEMPLATE_SPEC.md, which promises 38.
static func selection_for(block: Dictionary) -> Color:
	var b: Color = block["chrome_grad_b"]
	return b if luminance(b) >= 0.22 else block["accent"]


##
## Every button that answers a question is one of three things, and each has
## its own solid colour so none of them can be mistaken for a disabled one:
##   positive  Yes / OK / Save / Buy / Confirm  -> the theme's `good` green
##             (the baked "primary" variant IS this now, as is "good")
##   negative  No / Cancel / Close / Back       -> negative_fill(): `danger`
##             pulled NEGATIVE_SOFTEN of the way toward the field, so it reads
##             as "back out" and not as the destructive red ("danger" keeps that)
##   neutral   tools, steppers, view / load     -> neutral_fill(): the accent
## The translucent "secondary" face is kept ONLY for an unselected option in a
## picker row, where "quiet until chosen" is exactly the meaning wanted.
const NEGATIVE_SOFTEN := 0.3

static func positive_fill(block: Dictionary) -> Color:
	return block["good"]

static func negative_fill(block: Dictionary) -> Color:
	var d: Color = block["danger"]
	var field: Color = block["field"]
	# Toward a DARK field it mutes nicely; toward a PALE one it washes the red
	# out under its white label (3.8:1).
	if luminance(field) >= 0.5:
		return d.lerp(Color.BLACK, NEGATIVE_SOFTEN * 0.5)
	return d.lerp(field, NEGATIVE_SOFTEN)

static func neutral_fill(block: Dictionary) -> Color:
	return block["accent"]


## WCAG contrast ratio between two OPAQUE colours.
static func contrast_ratio(a: Color, b: Color) -> float:
	var la := _rel_luminance(a)
	var lb := _rel_luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _rel_luminance(c: Color) -> float:
	return 0.2126 * _to_linear(c.r) + 0.7152 * _to_linear(c.g) + 0.0722 * _to_linear(c.b)


static func _to_linear(channel: float) -> float:
	return channel / 12.92 if channel <= 0.04045 else pow((channel + 0.055) / 1.055, 2.4)


## The text colour that reads on `fill`.
##
## Those only worked because someone eyeballed them against Spectrum Night's
## specific mint and amber; an incoming theme picking a pale `danger` would have
## got unreadable white text with no warning.
static func ink_on(fill: Color) -> Color:
	if luminance(fill) < 0.5:
		return Color.WHITE
	var ink := Color(fill.r, fill.g, fill.b)
	ink.v = 0.13
	ink.s = minf(fill.s * 0.8, 0.65)
	return ink


## The fill for one energy type's cost pip / chip.
func energy_colour(type_name: String) -> Color:
	return ENERGY_COLOUR.get(type_name, ENERGY_COLOUR["Colorless"])


## Text colour to sit on top of energy_colour() for the same type.
func energy_fg(type_name: String) -> Color:
	if type_name in ENERGY_FG_DARK:
		return Color("1A1420")
	return Color.WHITE


## Solid fill for a status condition chip.
func status_colour(code: String) -> Color:
	var key := "status_" + code.to_lower()
	if THEMES[current].has(key):
		return col(key)
	return col("accent_2")


## One of the BATTLE dictionary's three-stop gradients, as [Color, Color, Color].
## ── WHICH BATTLE COLOURS FOLLOW THE THEME, AND WHICH DO NOT ──
## The VS screen is BRANDING: it is the game's own lockup, so its band and its
## word follow the chrome gradient and change with the theme.
##
## Win and loss are SEMANTIC. Green means you won and red means you lost in every
## theme, for the same reason the five status conditions and the eleven energy
## types do not move — the player learns the colour, and a theme that made a loss
## green would be actively misleading.
func battle_grad(key: String) -> Array:
	match key:
		# The chrome bar's own ramp, on the intro band.
		"band_intro_grad":
			return [col("chrome_grad_a"), col("chrome_grad_b"), col("chrome_grad_c")]
		# The word inside the badge.
		"vs_text_grad":
			return [col("chrome_grad_a").lightened(0.45),
				col("chrome_grad_b").lightened(0.40),
				col("chrome_grad_c").lightened(0.35)]
	if not BATTLE.has(key):
		push_warning("UITheme: no battle gradient '%s'" % key)
		return battle_grad("band_intro_grad")
	return BATTLE[key]


## A single colour out of the BATTLE dictionary — the side accents, the prize
## gold, the badge well.
func battle_col(key: String) -> Color:
	match key:
		# The two sides.
		"side_player":   return col("accent")
		"side_opponent": return col("accent_2")
		# The dark disc the badge ring is drawn around — the field, deepened.
		"badge_well":
			var well := col("field").darkened(0.45)
			well.a = 0.55
			return well
	if not BATTLE.has(key) or not (BATTLE[key] is Color):
		push_warning("UITheme: no battle colour '%s'" % key)
		return Color.MAGENTA
	return BATTLE[key]


## The band / ring stops for an outcome.
func outcome_grad(kind: String) -> Array:
	return battle_grad("band_%s_grad" % kind)


## The stops for the WORD inside the badge, for the same three kinds.
func outcome_text_grad(kind: String) -> Array:
	return battle_grad("%s_text_grad" % ("vs" if kind == "intro" else kind))


## Message-box chrome — "bg", "border", "shadow".
##
## DERIVED, not looked up.
func msgbox_col(key: String) -> Color:
	match key:
		"bg":
			# The field, a shade deeper, so the box reads as a panel cut out of the
			# screen it sits on rather than as a separate object.
			var bg := col("field").darkened(0.08)
			bg.a = 0.94
			return bg
		"border":
			return col_a("line", 0.15)
		"shadow":
			# A cast shadow is an absence of light, not a colour.
			return Color(0.0, 0.0, 0.0, 0.60)
		# The DIALOGUE box's own fill and text, which follow the Options "Message box"
		# row (GameState.msgbox_style_setting). "bg" above is the dark glass that other
		# panels share (card detail, evolution chooser) and never flips.
		"fill":
			return MSGBOX_LIGHT_FILL if msgbox_light() else msgbox_col("bg")
		"ink":
			return MSGBOX_LIGHT_INK if msgbox_light() else col("field_fg")
	push_warning("UITheme: no msgbox colour '%s'" % key)
	return Color.MAGENTA


# A pale, slightly warm glass rather than pure white, see-through enough that the map
# still reads behind it, with near-black ink.
const MSGBOX_LIGHT_FILL := Color(0.975, 0.965, 0.99, 0.82)
const MSGBOX_LIGHT_INK  := Color(0.09, 0.07, 0.13)

## True when the player picked the light message box in Options.
func msgbox_light() -> bool:
	var gs := get_node_or_null("/root/GameState")
	return gs != null and "msgbox_style_setting" in gs and String(gs.get("msgbox_style_setting")) == "light"


## Shop cash pill — "top", "bot", "fg".
func cash_pill_col(key: String) -> Color:
	return CASH_PILL.get(key, Color.MAGENTA)


## Boot splash chrome — see the SPLASH block for the key list.
##
## Mostly DERIVED.
func splash_col(key: String) -> Color:
	match key:
		# The mark.
		"mark_upper_a": return _splash_mark(0, "chrome_grad_a")
		"mark_upper_b": return _splash_mark(1, "chrome_grad_b")
		"mark_lower_a": return _splash_mark(2, "chrome_grad_b")
		"mark_lower_b": return _splash_mark(3, "chrome_grad_c")

		# The rule.
		"rule_near":  return col("accent")
		"rule_mid_l": return _with_alpha(_splash_stop("chrome_grad_b"), 0.35)
		"rule_mid_r": return _with_alpha(_splash_stop("chrome_grad_c"), 0.35)

		# The wordmark.
		"wordmark": return _splash_readable("chrome_fg", "field_fg")
		"tcg":      return col("field_fg")

		# The save select's New Game is BLUE on every theme — beside the green Continue
		# and the red Cancel it has to read as "neither".
		"new_game_top": return NEW_GAME_BLUE
		"new_game_bot": return NEW_GAME_BLUE
		"new_game_fg":  return ink_on(NEW_GAME_BLUE)
		"continue_top": return positive_fill(THEMES[current])
		"continue_bot": return positive_fill(THEMES[current])
		"continue_fg":  return ink_on(positive_fill(THEMES[current]))
		# The save select's Cancel: the game's standard negative face.
		"cancel_top":   return negative_fill(THEMES[current])
		"cancel_bot":   return negative_fill(THEMES[current])
		"cancel_fg":    return ink_on(negative_fill(THEMES[current]))
	# btn_hover, btn_press and fade are genuinely theme-independent: two neutral
	# state tints and a fade to black.
	return SPLASH.get(key, Color.MAGENTA)


##
## The mark is the chrome ramp, which on a vivid bar is perfect and on a flat
## near-black bar is three shades of black.
const SPLASH_MIN_CONTRAST := 2.0


func _splash_mark(i: int, stop_key: String) -> Color:
	if SPLASH_MARK_OVERRIDES.has(current):
		return SPLASH_MARK_OVERRIDES[current][i]
	return _splash_stop(stop_key)


func _splash_stop(stop_key: String) -> Color:
	var c: Color = col(stop_key)
	if contrast_ratio(c, col("field")) >= SPLASH_MIN_CONTRAST:
		return c
	var fallback: Color
	match stop_key:
		"chrome_grad_a": fallback = col("accent")
		"chrome_grad_c": fallback = col("accent_2")
		_:               fallback = col("accent").lerp(col("accent_2"), 0.5)
	return fallback


## `key` if it reads on the field, otherwise `fallback_key`.
func _splash_readable(key: String, fallback_key: String) -> Color:
	var c: Color = col(key)
	if contrast_ratio(c, col("field")) >= SPLASH_MIN_CONTRAST:
		return c
	return col(fallback_key)


static func _with_alpha(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, alpha)

# ─── Type ────────────────────────────────────────────────────────────────────

## Point size for a type role, already multiplied by ui_scale and rounded to a
## whole pixel — Godot rasterises at integer sizes and a fractional request gets
## truncated inconsistently between labels.
func size(role: String) -> int:
	if not TYPE.has(role):
		push_warning("UITheme: no type role '%s'" % role)
		return int(round(17.0 * ui_scale))
	return int(round(float(TYPE[role]["size"]) * ui_scale))


## Letter-spacing for a role, in em.
func tracking(role: String) -> float:
	if not TYPE.has(role):
		return 0.0
	return float(TYPE[role]["track"])


## Letter-spacing for a role in whole pixels, ready for
## `label.add_theme_constant_override("font_spacing_glyph", ...)`.
func tracking_px(role: String) -> int:
	return int(round(tracking(role) * float(size(role))))


## Whether a role is authored in uppercase.
func is_upper(role: String) -> bool:
	if not TYPE.has(role):
		return false
	return bool(TYPE[role]["upper"])


## Hundreds of match prompts were authored in ALL CAPS (with card and attack names
## uppercased into them) because the old roles uppercased everything anyway, so the ones
## that reach the screen through a shared path - the match header, the select prompts'
## buttons - pass through here.
const _NORMAL_CASE_SMALL := ["a", "an", "and", "as", "at", "by", "ex", "for", "from", "in", "into",
	"of", "on", "or", "the", "to", "with"]
const _NORMAL_CASE_CAPITALS := ["ESP", "EXP.ALL", "FF", "GL", "HANDY909", "HP", "TM", "TV", "VS", "WP", "δ"]

static func normal_case(text: String) -> String:
	text = accents(text)
	var letters := text.replace("δ", "")
	if letters.to_lower() == letters or letters.to_upper() != letters:
		return text
	var words := text.split(" ")
	for i in words.size():
		if words[i].rstrip(".,:;!?") in _NORMAL_CASE_CAPITALS:
			continue
		var w: String = words[i].to_lower()
		if not (i > 0 and w in _NORMAL_CASE_SMALL):
			var parts := w.split("-")
			for k in parts.size():
				if k == 0 or parts[k] != "ex":
					parts[k] = parts[k].substr(0, 1).to_upper() + parts[k].substr(1)
			w = "-".join(parts)
		words[i] = w
	return " ".join(words)


## Text is written with plain letters ("Pokemon", "Cafe") and shown with the accents they really have.
const _ACCENTED := {
	"Pokemon": "Pokémon", "POKEMON": "POKÉMON", "Pokeball": "Poké Ball", "Pokeballs": "Poké Balls",
	"Pokedex": "Pokédex", "POKEDEX": "POKÉDEX", "Pokegear": "Pokégear", "POKEGEAR": "POKÉGEAR",
	"PokeNav": "PokéNav", "POKENAV": "POKÉNAV", "Poke": "Poké", "POKE": "POKÉ", "Cafe": "Café", "CAFE": "CAFÉ",
}
static var _accent_words: RegEx = null

static func accents(text: String) -> String:
	if text.contains("Δ"):   # no card text uses a capital delta: it's a Delta Species δ after to_upper()
		text = text.replace("Δ", "δ")
	if not (text.containsn("poke") or text.containsn("cafe")):
		return text
	if _accent_words == null:
		_accent_words = RegEx.create_from_string("\\[img[^\\]]*\\][^\\[]*|(?<![\\w/])(%s)(?![\\w/])" % "|".join(_ACCENTED.keys()))
	var out := ""
	var last := 0
	for m in _accent_words.search_all(text):
		out += text.substr(last, m.get_start() - last) + String(_ACCENTED.get(m.get_string(), m.get_string()))
		last = m.get_end()
	return out + text.substr(last)


## Applies a role's casing to a string.
func cased(role: String, text: String) -> String:
	return text.to_upper() if is_upper(role) else text


## The font file a role is set in.
func font(role: String) -> Font:
	var path: String = FONT_UI_MEDIUM
	if TYPE.has(role):
		path = String(TYPE[role]["face"])
	return font_at(path)


##
## The complaint was that thin strokes at small sizes wash out.
##
##   hinting NORMAL + force_autohinter - snaps stems onto whole pixels, so a
##     vertical stroke is one solid pixel instead of two grey ones.
##   subpixel_positioning DISABLED     - glyph origins land on integers, so the
##     same letter rasterises identically everywhere instead of being resampled
##     at a fractional offset.
##   antialiasing GRAY                 - plain greyscale. LCD subpixel is sharper
##     still but fringes colour, which is worse on a coloured field.
##
## Applied once per face on first load, so it costs nothing per label.
const FONT_HINTING      := TextServer.HINTING_NORMAL
const FONT_AUTOHINT     := true
const FONT_SUBPIXEL     := TextServer.SUBPIXEL_POSITIONING_DISABLED
const FONT_ANTIALIASING := TextServer.FONT_ANTIALIASING_GRAY

## Any of the five faces by path, cached.
func font_at(path: String) -> Font:
	if _font_cache.has(path):
		return _font_cache[path]
	var f: Font = load(path)
	if f == null:
		push_error("UITheme: could not load font " + path)
		return ThemeDB.fallback_font
	# FontFile is the only class carrying these; a fallback Font or a
	# FontVariation is left alone.
	if f is FontFile:
		var ff := f as FontFile
		ff.antialiasing = FONT_ANTIALIASING
		ff.hinting = FONT_HINTING
		ff.force_autohinter = FONT_AUTOHINT
		ff.subpixel_positioning = FONT_SUBPIXEL
		ff.multichannel_signed_distance_field = false
	# The mockup sets them the same way (tabular-nums).
	if path == FONT_MONO:
		var tab := FontVariation.new()
		tab.base_font = f
		tab.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
		f = tab
	_font_cache[path] = f
	return f


## The face to use for CARD TEXT specifically — attack names, ability text,
## Pokemon names, anything read out of the set JSON.
##
## Baloo 2 (like Chakra Petch before it) has no  δ ★ ♀ ♂ α β γ  (verified with fontTools), like
## kenvector_future before it, and all seven appear in real card data: δ on every Delta Species
## card, ★ on every Pokemon Star, ♀/♂ on Nidoran.
func font_card(role: String = "body") -> Font:
	var cache_key := "card|" + role
	if _font_cache.has(cache_key):
		return _font_cache[cache_key]

	var variation := FontVariation.new()
	variation.base_font = font(role)

	var chain: Array[Font] = []
	if FileAccess.file_exists(FONT_SYMBOL_FALLBACK):
		var sym := FontFile.new()
		if sym.load_dynamic_font(FONT_SYMBOL_FALLBACK) == OK:
			chain.append(sym)
	variation.fallbacks = chain

	_font_cache[cache_key] = variation
	return variation

# ─── Metrics ─────────────────────────────────────────────────────────────────

## A layout metric in pixels, already multiplied by ui_scale.
func m(key: String) -> float:
	if not METRICS.has(key):
		push_warning("UITheme: no metric '%s'" % key)
		return 0.0
	return float(METRICS[key]) * ui_scale


## Metric rounded to a whole pixel — for anything fed to a container constant or
## a control size, where a fraction leaves a seam.
func mi(key: String) -> int:
	return int(round(m(key)))

# ─── Motion ──────────────────────────────────────────────────────────────────

## True when the player has asked for reduced motion.
##
## Read through GameState rather than cached, and guarded so this autoload does
## not care whether it loaded before or after GameState.
func motion_reduced() -> bool:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return false
	if not ("reduce_motion_setting" in gs):
		return false
	return String(gs.get("reduce_motion_setting")) == "where_possible"


# ─── Theme switching ─────────────────────────────────────────────────────────

## The player-facing name for a theme id.
func theme_display_name(theme_id: String) -> String:
	if THEME_NAMES.has(theme_id):
		return String(THEME_NAMES[theme_id])
	var words: PackedStringArray = []
	for part in theme_id.split("_", false):
		words.append(part.capitalize())
	return " ".join(words)


# ─── Look and mode ───────────────────────────────────────────────────────────
# Every theme id is `<look>_<mode>` — "umbreon_dark", "sunset_light".
#
# Both halves are derived by walking THEMES.

## The look half of an id.
const THEME_MODE_NAMES := ["dark", "light"]

func theme_look_of(theme_id: String) -> String:
	var cut := theme_id.rfind("_")
	if cut > 0 and theme_id.substr(cut + 1) in THEME_MODE_NAMES:
		return theme_id.substr(0, cut)
	return theme_id


## The mode half of an id.
func theme_mode_of(theme_id: String) -> String:
	var cut := theme_id.rfind("_")
	if cut > 0 and theme_id.substr(cut + 1) in THEME_MODE_NAMES:
		return theme_id.substr(cut + 1)
	return ""


## Every look, once each, in declaration order.
func theme_looks() -> Array:
	var out: Array = []
	for theme_id in THEMES.keys():
		var look := theme_look_of(String(theme_id))
		if not (look in out):
			out.append(look)
	return out


## Every mode, once each, in the order they first appear.
func theme_modes() -> Array:
	var out: Array = []
	for theme_id in THEMES.keys():
		var mode := theme_mode_of(String(theme_id))
		if mode != "" and not (mode in out):
			out.append(mode)
	return out


## Puts a look and a mode back together.
func compose_theme(look: String, mode: String) -> String:
	var wanted := "%s_%s" % [look, mode]
	if THEMES.has(wanted):
		return wanted
	for theme_id in THEMES.keys():
		if theme_look_of(String(theme_id)) == look:
			return String(theme_id)
	return DEFAULT_THEME


## Title-cased name for one half of an id, for the two picker rows.
func theme_part_name(part: String) -> String:
	return part.capitalize()


## Switch theme.
func set_theme(theme_name: String) -> void:
	if not THEMES.has(theme_name):
		push_warning("UITheme: unknown theme '%s'" % theme_name)
		return
	if theme_name == current:
		return
	current = theme_name
	theme_changed.emit()
