extends RefCounted

# First matching saved flag wins. Paths allow absent optional art to fall back.
const RULES := []
const DEFAULT := "interrogation"
const BACKDROPS := {
	DEFAULT: {
		"image": "res://assets/menu/interrogation.svg",
		"overlay": "res://scripts/ui/InterrogationOverlay.gd",
		"ambience": "room_tone",
		"vhs": 0.78,
	},
}


static func resolve(slot: Dictionary) -> String:
	var flags: Array = slot.get("flags", [])
	for rule in RULES:
		if rule.flag in flags:
			return rule.id
	return DEFAULT


static func load_config(id: String) -> Dictionary:
	for key in [id, DEFAULT]:
		var config: Dictionary = BACKDROPS.get(key, {})
		var path: String = config.get("image", "")
		if not path.is_empty() and ResourceLoader.exists(path):
			var image := load(path) as Texture2D
			if image != null:
				var result := config.duplicate()
				result.texture = image
				return result
	return {}
