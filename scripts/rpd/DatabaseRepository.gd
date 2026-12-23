extends RefCounted
class_name DatabaseRepository

var _index: Dictionary[String, DatabaseRecord] = {}


func _init(records: Array) -> void:
	for record: DatabaseRecord in records:
		if record.id.is_empty() or _index.has(record.id):
			push_error("Invalid database ID: " + record.id)
			continue
		_index[record.id] = record


func lookup(id: String) -> DatabaseRecord:
	var record: DatabaseRecord = _index.get(id)
	if record and (record.required_flag.is_empty() or GameManager.has_flag(record.required_flag)):
		return record
	return null


func available() -> Array[DatabaseRecord]:
	var records: Array[DatabaseRecord] = []
	for id in _index:
		var record := lookup(id)
		if record:
			records.append(record)
	return records
