extends Resource
class_name RpdDirectory

@export var records: Array[DatabaseRecord]
@export var messages: Array[WorldDocument]
@export var game_date: String


func inbox() -> Array[WorldDocument]:
	var result: Array[WorldDocument] = []
	for message in messages:
		if message.kind == "email" and (message.required_flag.is_empty() or GameManager.has_flag(message.required_flag)):
			result.append(message)
	return result
