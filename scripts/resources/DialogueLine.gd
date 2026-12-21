extends Resource
class_name DialogueLine

@export var speaker: String = ""
@export_multiline var text: String = ""
@export var internal_thought: bool = false
@export var portrait_emotion: String = ""
@export var cinematic: String = ""
@export var required_url: String = ""
@export var choices: Array[DialogueChoice] = []


static func from_entry(entry: Dictionary) -> DialogueLine:
	var line := DialogueLine.new()
	line.speaker = entry.get("speaker", "")
	line.text = LocalizationManager.get_entry_text(entry)
	line.internal_thought = entry.get("internal", false)
	line.portrait_emotion = entry.get("emotion", entry.get("portrait", ""))
	line.cinematic = entry.get("cinematic", "")
	return line


# Only a directed shot carries emotion across lines. Untagged ordinary lines
# retain their original per-line semantics. State contains no resource objects.
static func portrait_state(previous: Dictionary, speaker_id: String, emotion: String, cue: String) -> Dictionary:
	var shot: String = previous.get("shot", "")
	var subject: String = previous.get("subject", "")
	var current: String = previous.get("emotion", "")
	if cue != "" and cue != "reset":
		var parts := cue.split(".", true, 1)
		var target := parts[0] if parts.size() == 2 else speaker_id
		if target != subject:
			current = ""
		subject = target
		shot = parts[-1]
	if shot.is_empty():
		return {"subject": speaker_id, "emotion": emotion}
	if speaker_id == subject and not emotion.is_empty():
		current = emotion
	if cue == "reset":
		return {"subject": speaker_id, "emotion": current if speaker_id == subject else emotion}
	return {"subject": subject, "emotion": current, "shot": shot}
