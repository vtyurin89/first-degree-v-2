extends RefCounted
class_name DatabaseSearchService

static var _spaces := RegEx.create_from_string("[\\s\\p{Z}]+")


static func normalize(text: String) -> String:
	return _spaces.sub(text.to_lower(), " ", true).strip_edges()


static func search(query: String, locale: String, records: Array) -> Array[DatabaseRecord]:
	var result: Array[DatabaseRecord] = []
	var key := normalize(query)
	if key.is_empty():
		return result
	var tokens := key.split(" ")
	var ranks := {}
	for record: DatabaseRecord in records:
		var forms := PackedStringArray()
		var parts: Array[String] = []
		for name_locale in record.names:
			forms.append(normalize(record.display_name(name_locale)))
			for part in record.names[name_locale]:
				parts.append(normalize(part))
		for alias in record.aliases:
			parts.append(normalize(alias))
		var matches := true
		for token in tokens:
			if not parts.any(func(part): return token in part):
				matches = false
				break
		if matches:
			var rank := 0 if key in forms else (1 if key in parts else 2)
			ranks[record] = str(rank) + normalize(record.display_name(locale)) + "\t" + record.id
			result.append(record)
	result.sort_custom(func(a, b): return ranks[a] < ranks[b])
	return result
