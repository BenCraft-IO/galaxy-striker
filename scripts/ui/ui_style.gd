class_name UIStyle
## Shared neon look for every Galaxy Striker screen (Phase 6).
## One palette, one button style, one panel style — every menu and the HUD
## build their widgets through these helpers so the game looks consistent.
## All art is code-drawn (StyleBoxFlat / default font); no external assets.

const COLOR_BG := Color(0.023, 0.008, 0.055, 1.0)
const COLOR_PANEL := Color(0.08, 0.03, 0.18, 0.92)
const COLOR_PANEL_BORDER := Color(0.85, 0.45, 1.0, 0.7)
const COLOR_VIOLET := Color(0.85, 0.45, 1.0)
const COLOR_MAGENTA := Color(1.0, 0.36, 0.88)
const COLOR_CYAN := Color(0.35, 0.9, 1.0)
const COLOR_AMBER := Color(1.0, 0.7, 0.28)
const COLOR_TEXT := Color(0.93, 0.93, 0.98)
const COLOR_MUTED := Color(0.62, 0.62, 0.78)
const COLOR_DANGER := Color(1.0, 0.35, 0.4)
const COLOR_GOOD := Color(0.45, 1.0, 0.6)

const FONT_TITLE := 64
const FONT_HEADING := 32
const FONT_BODY := 20
const FONT_BUTTON := 24
const FONT_SMALL := 16

## Extracted player-ship sprites (assets/ships/<id>/<id>.png, 11-ship
## roster) per selectable ship id from data/ships.json. The old atlas-2
## player_small.png is kept as the fallback for unknown ids.
const SHIP_TEXTURES := {
	"aurora": "res://assets/ships/aurora/aurora.png",
	"vulcan": "res://assets/ships/vulcan/vulcan.png",
	"nyx": "res://assets/ships/nyx/nyx.png",
	"orion": "res://assets/ships/orion/orion.png",
	"zenith": "res://assets/ships/zenith/zenith.png",
	"celestia": "res://assets/ships/celestia/celestia.png",
	"nova": "res://assets/ships/nova/nova.png",
	"vega": "res://assets/ships/vega/vega.png",
	"lyra": "res://assets/ships/lyra/lyra.png",
	"astra": "res://assets/ships/astra/astra.png",
	"solis": "res://assets/ships/solis/solis.png",
}
const SHIP_TEXTURE_FALLBACK := "res://assets/ships/player/player_small.png"

## Upgrade-track icons (extracted sprites, assets/).
const UPGRADE_ICONS := {
	"hull_plating": "res://assets/powerups/powerup_shield.png",
	"laser_damage": "res://assets/projectiles/laser_cyan.png",
	"fire_rate": "res://assets/powerups/powerup_rapid.png",
	"engine_boost": "res://assets/ships/player/engine_flame.png",
	"shield_capacity": "res://assets/ui/shield_dome.png",
}


static func ship_texture(ship_id: String) -> Texture2D:
	var path: String = str(SHIP_TEXTURES.get(ship_id, SHIP_TEXTURE_FALLBACK))
	var tex := load(path) as Texture2D
	return tex


## A ship sprite that fits inside a (width x height) box, keeping its
## aspect ratio. TextureRects never stretch sprites here.
static func make_ship_preview(ship_id: String, height: float = 110.0) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = ship_texture(ship_id)
	rect.custom_minimum_size = Vector2(height * 0.95, height)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func make_icon(path: String, size: float = 40.0) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = load(path) as Texture2D
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## A small bordered chip: TITLE on one line, value on the next.
## Both lines are no-wrap, so a chip can never stack letters.
static func make_stat_chip(title: String, value: String, accent: Color = COLOR_CYAN) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", panel_style(Color(0.1, 0.04, 0.22, 0.9), accent, 1, 8))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	chip.add_child(box)
	var title_label := make_label(title, FONT_SMALL, COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(title_label)
	var value_label := make_label(value, 20, COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(value_label)
	chip.set_meta("value_label", value_label)
	return chip


static func set_chip_value(chip: PanelContainer, value: String) -> void:
	var label := chip.get_meta("value_label") as Label
	if label != null:
		label.text = value


## Section header inside a screen: coloured label + thin rule.
static func make_section_header(text: String) -> Label:
	var label := make_label(text, 18, COLOR_VIOLET)
	return label


static func make_divider(parent: Control) -> ColorRect:
	var sep := ColorRect.new()
	sep.color = Color(0.85, 0.45, 1.0, 0.3)
	sep.custom_minimum_size = Vector2(0, 2)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(sep)
	return sep


static func panel_style(bg: Color = COLOR_PANEL, border: Color = COLOR_PANEL_BORDER, border_width: int = 2, radius: int = 10) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 16.0
	box.content_margin_right = 16.0
	box.content_margin_top = 12.0
	box.content_margin_bottom = 12.0
	return box


static func button_styles(button: Button, accent: Color = COLOR_CYAN) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.12, 0.05, 0.26, 1.0)
	normal.border_color = accent
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 20.0
	normal.content_margin_right = 20.0
	normal.content_margin_top = 10.0
	normal.content_margin_bottom = 10.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.22, 0.09, 0.42, 1.0)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = accent
	pressed.border_color = Color.WHITE
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.07, 0.05, 0.12, 1.0)
	disabled.border_color = Color(0.35, 0.35, 0.45, 0.6)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color(0.05, 0.02, 0.1))
	button.add_theme_color_override("font_disabled_color", COLOR_MUTED)


static func make_button(text: String, font_size: int = FONT_BUTTON, accent: Color = COLOR_CYAN, min_size: Vector2 = Vector2(300, 58)) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.add_theme_font_size_override("font_size", font_size)
	button_styles(button, accent)
	# Phase 7: every UI button clicks (HUD FIRE uses button_down/up,
	# not pressed, so it stays silent).
	button.pressed.connect(func() -> void: AudioManager.play_ui_click())
	return button


## Device-feedback fix (2026-12-08): labels do NOT wrap by default
## any more. The old default (AUTOWRAP_WORD_SMART on every label) let
## containers squeeze a label to ~0 width — that is exactly how
## "HULL PLATING" stacked one letter per line in the Hangar (an
## autowrapped label reports almost no minimum width, so its HBox
## sibling with EXPAND_FILL took all the space). Pass wrap=true only
## for body/description text that sits full-width in a VBox, where
## wrapping is safe.
static func make_label(text: String, font_size: int = FONT_BODY, color: Color = COLOR_TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = align
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	return label


static func make_title(text: String, font_size: int = FONT_HEADING, color: Color = COLOR_VIOLET) -> Label:
	return make_label(text, font_size, color, HORIZONTAL_ALIGNMENT_CENTER)


static func make_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", panel_style())
	return panel


static func make_vbox(parent: Control, separation: int = 12) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	parent.add_child(box)
	return box


static func make_hbox(parent: Control, separation: int = 12) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	parent.add_child(box)
	return box


static func make_spacer(parent: Control, height: int) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(1, height)
	parent.add_child(spacer)
	return spacer


static func make_slider() -> HSlider:
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(320, 28)
	slider.add_theme_stylebox_override("slider", panel_style(Color(0.12, 0.05, 0.26), COLOR_VIOLET, 1, 6))
	slider.add_theme_stylebox_override("grabber_area", panel_style(COLOR_CYAN, COLOR_CYAN, 0, 6))
	slider.add_theme_stylebox_override("grabber_area_highlight", panel_style(COLOR_MAGENTA, COLOR_MAGENTA, 0, 6))
	return slider


static func stat_bar(value: int, max_value: int) -> String:
	var filled := ""
	var empty := ""
	var count := clampi(value, 0, max_value)
	for i in max_value:
		if i < count:
			filled += "■"
		else:
			empty += "□"
	return filled + empty
