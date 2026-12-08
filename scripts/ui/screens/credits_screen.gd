class_name CreditsScreen
extends MenuScreen
## Credits — UI workstream restyle. Logo + ship preview over the
## starfield (light dim), static credits text.

func _init() -> void:
	screen_title = "CREDITS"
	localized_title_key = "credits"
	dim_alpha = 0.45


func _build_content() -> void:
	var logo := UIStyle.make_icon("res://assets/ui/logo_galaxy_striker.png", 118.0)
	logo.custom_minimum_size = Vector2(320, 117)
	_content.add_child(logo)
	_content.add_child(UIStyle.make_ship_preview("striker_mk1", 100.0))
	_content.add_child(UIStyle.make_label(Localization.translate("subtitle", GameManager.language), 18, UIStyle.COLOR_CYAN, HORIZONTAL_ALIGNMENT_CENTER))
	_content.add_child(UIStyle.make_label("Built with Godot 4.3 and GDScript", 16, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	_content.add_child(UIStyle.make_label("Design and code: Ruhi (Muse) with Ben", 16, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	_content.add_child(UIStyle.make_label("All ships, art and audio are original works made for this game.", 15, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true))
	_content.add_child(UIStyle.make_label("Godot Engine is free and open-source software (MIT license).", 15, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true))
	_content.add_child(UIStyle.make_label("Thank you for playing!", 18, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER))
