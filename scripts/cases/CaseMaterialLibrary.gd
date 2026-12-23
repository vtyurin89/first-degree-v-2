extends Resource
class_name CaseMaterialLibrary

@export var cases: Dictionary
var _items: Dictionary[String, CaseMaterial] = {}


func case_available(id: String) -> bool:
	if not cases.has(id):
		return false
	var flag: String = cases[id].get("required_flag", "")
	return flag.is_empty() or GameManager.has_flag(flag)


func get_material(id: String) -> CaseMaterial:
	if _items.is_empty():
		for case_id in cases:
			var entries: Dictionary = cases[case_id].materials
			for code in entries:
				var item := CaseMaterial.new(case_id, code, entries[code])
				_items[item.id] = item
	var item: CaseMaterial = _items.get(id)
	return item if item and case_available(item.case_id) and item.available() else null


func list(section: String, folder := "", query := "") -> Array[CaseMaterial]:
	var result: Array[CaseMaterial] = []
	var key := query.strip_edges().to_lower()
	for case_id in cases:
		if folder != "" and case_id != folder:
			continue
		for code in cases[case_id].materials:
			var item := get_material(case_id + "-" + code)
			if item and item.section == section and (key.is_empty() or key in item.id.to_lower() or key in tr(item.title_key).to_lower()):
				result.append(item)
	return result
