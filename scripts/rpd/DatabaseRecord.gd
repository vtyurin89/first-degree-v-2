extends Resource
class_name DatabaseRecord

@export var id: String
# Locale -> [first, optional middle, last]. Names remain searchable across locales.
@export var names: Dictionary
@export var aliases: PackedStringArray
@export var portrait: Texture2D
@export var birth_date: String
@export var age: int
@export var status_key: String
@export var sections: Array[Dictionary]
@export var related_cases: PackedStringArray
@export var related_records: PackedStringArray
@export var required_flag: String


func display_name(locale: String) -> String:
	return " ".join(names.get(locale, names.get("en", [])))


func age_at(date: String) -> int:
	# ISO calendar dates, never the host machine's clock.
	if date.length() != 10 or birth_date.length() != 10:
		return age
	return date.left(4).to_int() - birth_date.left(4).to_int() - int(date.right(5) < birth_date.right(5))
