extends Node

# godot --headless --path . res://tests/RpdDataTest.tscn
var failures := 0


func check(ok: bool, context: String) -> void:
	if not ok:
		failures += 1
		push_error(context)


func _ready() -> void:
	var repository := DatabaseRepository.new(RpdPage.DIRECTORY.records)
	var queries := {
		"Кроуфорд": ["alex", "anna"], "Crowford": ["alex", "anna"],
		"Анна Кроуфорд": ["anna"], "Anna Crowford": ["anna"],
		"Алекс Кроуфорд": ["alex"], "Alex Crowford": ["alex"],
		"Кроу": ["alex", "anna"], "Сколфилд": ["scolfield"],
		"Schofield": ["scolfield"], "сКоЛфИлД": ["scolfield"],
		"Несуществующая фамилия": [], "   ": [], "\tCroWford  АнНа ": ["anna"],
		"James   EDW": ["scolfield"], "Scolfield": ["scolfield"]}
	for locale in ["ru", "en"]:
		for query in queries:
			var hits := DatabaseSearchService.search(query, locale, repository.available())
			check(hits.map(func(person): return person.id) == queries[query], locale + ": " + query)
	var extra := DatabaseRecord.new()
	extra.id = "fixture"
	extra.names = {"en": ["Crowford", "Fixture"]}
	extra.aliases = PackedStringArray(["Test alias"])
	extra.required_flag = "qa_access"
	var records := repository.available()
	records.append(extra)
	var extended := DatabaseRepository.new(records)
	check(extended.lookup(extra.id) == null, "Restricted record")
	GameManager.add_flag(extra.required_flag)
	check(DatabaseSearchService.search("alias", "ru", extended.available()) == [extra], "Fourth record")
	check(DatabaseSearchService.search("Crowford", "en", extended.available()).size() == 3, "Shared name")
	var lib := RpdPage.LIBRARY
	var expected := {"media": "DEG", "files": "AH", "physical": "BCFIJ"}
	for section in expected:
		var codes := lib.list(section, "4417-C").map(func(item): return item.letter)
		codes.sort()
		check("".join(codes) == expected[section], section)
	check(lib.list("media", "", "4417-c-d") == [lib.get_material("4417-C-D")], "Media ID")
	check(lib.list("media", "", "4417-C").size() == 3, "Case ID")
	check(lib.list("media", "other", "4417-C").is_empty(), "Search scope")
	var event := DiscoveryEvent.new()
	event.event_id = "fixture_note"
	event.type = "CLUE"
	event.notebook_text_key = "OS_TIME"
	DiscoveryEventManager.registry[event.event_id] = event
	var sample := CaseMaterial.new("fixture", "F", {"section":"physical", "title":"OS_TIME",
		"details":{"first":{"discovery":event.event_id}, "second":{}}, "study_details":["first", "second"]})
	var energy := GameManager.player_energy
	sample.view()
	sample.inspect("first")
	check(sample.viewed() and not sample.studied(), "Partial study")
	var snapshot := GameManager.capture_state()
	GameManager.reset_run()
	GameManager.restore_state(snapshot)
	sample.inspect("first")
	sample.inspect("second")
	check(sample.studied() and NotebookManager.get_entries().size() == 1, "Idempotent discovery after load")
	check(energy == GameManager.player_energy, "Energy")
	print("RPD data checks, failures: ", failures)
	get_tree().quit(int(failures > 0))
