extends RefCounted
class_name CaseMaterial

var id: String
var case_id: String
var letter: String
var section: String
var title_key: String
var kind: String
var rows: Array
var images: Array
var metadata: Dictionary
var details: Dictionary
var _data: Dictionary


func _init(investigation: String, code: String, data: Dictionary) -> void:
	case_id = investigation
	letter = code
	id = case_id + "-" + code
	_data = data
	section = data.section
	title_key = data.title
	kind = data.get("kind", "text")
	rows = data.get("rows", [])
	images = data.get("images", [])
	metadata = data.get("metadata", {})
	details = data.get("details", {})


func available() -> bool:
	var flag: String = _data.get("required_flag", "")
	return flag.is_empty() or GameManager.has_flag(flag)


func viewed() -> bool:
	return GameManager.has_flag("viewed:" + id)


func studied() -> bool:
	return GameManager.has_flag("studied:" + id)


func view() -> void:
	if available():
		GameManager.add_flag("viewed:" + id)


# A physical reader uses these same events. No completion rule means viewed only.
func inspect(detail: String) -> void:
	if not available() or not viewed() or not details.has(detail):
		return
	var key := "detail:" + id + ":" + detail
	if not GameManager.has_flag(key) and _apply(details[detail]):
		GameManager.add_flag(key)
	var required: Array = _data.get("study_details", [])
	if not required.is_empty() and required.all(func(d): return GameManager.has_flag("detail:" + id + ":" + d)):
		_complete()


func finish_reading() -> void:
	if available() and viewed() and can_finish_reading():
		_complete()


func can_finish_reading() -> bool:
	return not studied() and _data.get("study_on_read", false) and not rows.is_empty()


func _complete() -> void:
	if not studied() and _apply(_data.get("completion", {})):
		GameManager.add_flag("studied:" + id)


func _apply(effect: Dictionary) -> bool:
	var event: String = effect.get("discovery", "")
	if event != "" and not DiscoveryEventManager.is_triggered(event):
		if DiscoveryEventManager.get_event_cost(event) != 0 or not DiscoveryEventManager.trigger_event(event):
			return false
	GameManager.add_flag(effect.get("flag", ""))
	if effect.has("objective") and ObjectiveManager.is_active(effect.objective):
		ObjectiveManager.complete_objective(effect.objective)
	return true
