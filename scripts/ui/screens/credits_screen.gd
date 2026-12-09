class_name CreditsScreen
extends MenuScreen
## Credits — Job 2 rewrite (2026-12-09), links corrected 2026-12-09.
## Creator credit is BenCraft-IO: "Created By BenCraft-IO", and the
## development note reads "BenCraft-IO and it's team" (Ben's words).
## The old "Design and code: Ruhi (Muse) with Ben" line and the "all
## art and audio are original works" claim are gone — the artwork is
## AI-generated atlas art (cleaned and cut by the team) and the audio
## is synthesized, and the credits say so honestly. Development tools
## are acknowledged only in the technical acknowledgements section,
## never as creators. Social links open the verified public profiles
## externally (OS.shell_open — the game itself stays fully offline,
## no social login to play). GitHub and Telegram were verified live
## on 2026-12-09; X is Ben's personal account @benjiralahi, corrected
## by Ben on 2026-12-09 (was @nanogain_x). No link to the game's own
## GitHub repo is shown — Ben does not want the source linked in-game.

const SOCIAL_URLS := {
	"github": "https://github.com/BenCraft-IO",
	"x": "https://x.com/benjiralahi",
	"telegram": "https://t.me/benjiralahi",
}

## Link buttons by key ("github" / "x" / "telegram") — the
## smoke test reads this to check the links without opening a browser.
var _link_buttons: Dictionary = {}


func _init() -> void:
	screen_title = "CREDITS"
	localized_title_key = "credits"
	dim_alpha = 0.45


func _build_content() -> void:
	var logo := UIStyle.make_icon("res://assets/ui/logo_galaxy_striker.png", 118.0)
	logo.custom_minimum_size = Vector2(320, 117)
	_content.add_child(logo)
	# First ship + final ship side by side (Ben, 2026-12-09):
	# Aurora is where the journey starts, Celestia is where it ends.
	var ship_row := UIStyle.make_hbox(_content, 12)
	ship_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ship_row.add_child(UIStyle.make_ship_preview("aurora", 100.0))
	ship_row.add_child(UIStyle.make_ship_preview("celestia", 100.0))
	_content.add_child(UIStyle.make_label(Localization.translate("subtitle", GameManager.language), 18, UIStyle.COLOR_CYAN, HORIZONTAL_ALIGNMENT_CENTER))
	_content.add_child(UIStyle.make_label("Created By BenCraft-IO", 28, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER))
	_content.add_child(UIStyle.make_label("Game concept, creative direction and project ownership: BenCraft-IO and it's team.", 16, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER, true))
	_content.add_child(UIStyle.make_label("Developed with Godot Engine 4.3", 16, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	# FOLLOW THE DEVELOPER — verified public profiles only.
	_content.add_child(UIStyle.make_section_header("FOLLOW THE DEVELOPER"))
	UIStyle.make_divider(_content)
	_add_link_button("github", "GitHub  •  BenCraft-IO", UIStyle.COLOR_CYAN)
	_add_link_button("x", "X  •  @benjiralahi", UIStyle.COLOR_CYAN)
	_add_link_button("telegram", "Telegram  •  @benjiralahi", UIStyle.COLOR_CYAN)
	# TECHNOLOGY
	_content.add_child(UIStyle.make_section_header("TECHNOLOGY"))
	UIStyle.make_divider(_content)
	_content.add_child(UIStyle.make_label("Godot Engine 4.3 + GDScript", 16, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	_content.add_child(UIStyle.make_label("Godot Engine is free and open-source software (MIT license).", 15, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true))
	# ACKNOWLEDGEMENTS — honest about art and audio.
	_content.add_child(UIStyle.make_section_header("ACKNOWLEDGEMENTS"))
	UIStyle.make_divider(_content)
	_content.add_child(UIStyle.make_label("Ship and enemy artwork: AI-generated atlas artwork, cleaned and cut by the team — not hand-drawn originals.", 15, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true))
	_content.add_child(UIStyle.make_label("Audio: synthesized sound effects and music — no licensed tracks.", 15, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true))
	_content.add_child(UIStyle.make_label("Thank you for playing!", 18, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER))


func _add_link_button(key: String, text: String, accent: Color) -> void:
	var button := UIStyle.make_button(text, 18, accent, Vector2(300, 50))
	var url := str(SOCIAL_URLS.get(key, ""))
	button.pressed.connect(func() -> void: OS.shell_open(url))
	_link_buttons[key] = button
	_content.add_child(button)
