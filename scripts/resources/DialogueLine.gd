extends Resource
class_name DialogueLine

@export var speaker: String = ""
@export_multiline var text: String = ""
@export_enum("Speech", "Thought") var type := "Speech"
@export var internal_thought: bool:
	get: return type == "Thought"
	set(value): type = "Thought" if value else "Speech"
@export var direction: Dictionary = {}
@export var portrait_emotion: String = ""
@export var cinematic: String = ""
@export var required_url: String = ""
@export var choices: Array[DialogueChoice] = []


static func from_entry(entry: Dictionary) -> DialogueLine:
	var line := DialogueLine.new()
	line.speaker = entry.get("speaker", "")
	line.text = LocalizationManager.get_entry_text(entry)
	line.internal_thought = is_thought(entry)
	if line.internal_thought:
		line.speaker = "anna"
	for key in ["anna", "npc", "blocking", "beat", "npc_fade"]:
		if entry.has(key):
			line.direction[key] = entry[key]
	line.portrait_emotion = entry.get("emotion", entry.get("portrait", ""))
	line.cinematic = entry.get("cinematic", "")
	return line


static func is_thought(meta: Dictionary) -> bool:
	if meta.has("type"):
		return str(meta.type).to_lower() == "thought"
	return str(meta.get("internal", false)).to_lower() == "true"


# Only JSON-safe values go into Ink's existing current-node snapshot.
static func stage_state(previous: Dictionary, speaker_id: String, tags: Dictionary) -> Dictionary:
	var state := previous.duplicate(true)
	var actors: Dictionary = state.get("actors", {})
	var anna: Dictionary = state.get("anna", {})
	var emotion := str(tags.get("emotion", tags.get("portrait", ""))).to_lower()
	var cue := str(tags.get("cinematic", ""))
	if speaker_id == "anna" and not emotion.is_empty():
		anna["emotion"] = emotion
	if cue == "reset":
		anna.erase("shot")
	elif not cue.is_empty():
		anna["shot"] = cue.trim_prefix("anna.").to_snake_case()
	elif tags.has("anna"):
		var pose := str(tags.anna).to_lower()
		match pose:
			"hide": anna = {"hidden": true}
			"auto": anna = {}
			_: anna = {"emotion": pose}
	state["anna"] = anna

	# Old conversations introduce their first NPC via speaker, never via Anna's thoughts.
	if speaker_id != "anna" and CharacterDatabase.get_character(speaker_id) != null:
		if actors.is_empty() and not tags.has("npc"):
			actors[speaker_id] = {"emotion": "neutral"}
		if actors.has(speaker_id) and not emotion.is_empty():
			actors[speaker_id].emotion = emotion
	for command in str(tags.get("npc", "")).split(",", false):
		var pair := command.strip_edges().split(".", true, 1)
		if pair.size() != 2 or pair[0] == "anna" or CharacterDatabase.get_character(pair[0]) == null:
			push_warning("[Dialogue] Unknown NPC cue: " + command)
			continue
		var actor: Dictionary = actors.get(pair[0], {})
		actor["hidden"] = pair[1] == "hide"
		if not actor.hidden and pair[1] != "show":
			actor["emotion"] = pair[1].to_lower()
		actors[pair[0]] = actor
	for placement in str(tags.get("blocking", "")).split(",", false):
		var parts := placement.split(" ", false)
		if parts.size() != 3 or not actors.has(parts[0]) or not parts[1].is_valid_float() or not parts[2].is_valid_float():
			push_warning("[Dialogue] Invalid blocking: " + placement)
			continue
		actors[parts[0]]["x"] = clampf(parts[1].to_float(), 0.0, 1.0)
		actors[parts[0]]["scale"] = clampf(parts[2].to_float(), 0.5, 1.5)
	state["actors"] = actors
	return state
