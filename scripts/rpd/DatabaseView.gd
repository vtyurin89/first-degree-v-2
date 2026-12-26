extends RpdPage

var repository := DatabaseRepository.new(DIRECTORY.records)
var draft := ""
var query := ""
var selected := ""


func build() -> void:
	var record := repository.lookup(selected)
	var title := row(self)
	heading(title, tr("OS_REGISTRY"))
	if record:
		title.add_spacer(false)
		action(title, "‹   " + tr("OS_BACK"), _select.bind(""))
	var input := search_bar("OS_NAME_QUERY", draft, func(value): draft = value, _submit)
	if record:
		_show_record(list_body(), record)
		return
	selected = ""
	input.grab_focus.call_deferred()
	input.caret_column = draft.length()
	var body := list_body()
	var locale := LocalizationManager.current_locale
	var results := DatabaseSearchService.search(query, locale, repository.available())
	if results.is_empty():
		label(panel(body, P.OS_PAPER, 20), tr("OS_BEGIN" if DatabaseSearchService.normalize(query).is_empty() else "OS_NO_PERSON"))
	for person in results:
		var line := row(body, 4)
		if person.portrait:
			picture(line, person.portrait, Vector2(54, 68))
		var text := person.display_name(locale)
		if person.status_key:
			text += "\n" + tr(person.status_key)
		var hit := action(line, text, _select.bind(person.id), "record")
		hit.alignment = HORIZONTAL_ALIGNMENT_LEFT
		hit.size_flags_horizontal = FILL
		hit.custom_minimum_size.y = 68


func _submit() -> void:
	query = draft
	_select("")


func _select(id: String) -> void:
	selected = id
	refresh()


func _show_record(body: Control, record: DatabaseRecord) -> void:
	var header := row(panel(body, P.OS_PAPER, 11))
	if record.portrait:
		picture(header, record.portrait, Vector2(110, 140))
	var info := column(header)
	label(info, record.display_name(LocalizationManager.current_locale), 24, true, P.OS_INK, true)
	if record.status_key:
		label(info, tr(record.status_key), 18, true, P.OS_MUTED)
	field(info, "OS_DOB", record.birth_date)
	var age := record.age_at(DIRECTORY.game_date)
	if age > 0:
		field(info, "OS_AGE", str(age))
	for section in record.sections:
		var flag: String = section.get("required_flag", "")
		if flag and not GameManager.has_flag(flag):
			continue
		var block := column(panel(body, P.OS_PAPER, 10))
		heading(block, tr(section.title))
		if section.get("restricted", false):
			label(block, tr("OS_RESTRICTED"), 17, true, P.OS_ALERT)
			continue
		for key in section.get("fields", {}):
			field(block, key, tr(section.fields[key]))
		if section.has("body"):
			label(block, tr(section.body), 18, false, P.OS_INK, true)
	for id in record.related_cases:
		if LIBRARY.case_available(id):
			field(body, "OS_RELATED", id + "   /   " + tr(LIBRARY.cases[id].title))
	for id in record.related_records:
		var other := repository.lookup(id)
		if other:
			action(body, tr("OS_PEOPLE") + "   /   " + other.display_name(LocalizationManager.current_locale), _select.bind(id), "record")
