extends RpdPage

var selected := ""
var personal_inbox := true


func build() -> void:
	var messages: Array[WorldDocument] = []
	if personal_inbox:
		messages = DIRECTORY.inbox()
	for message in messages:
		if message.id == selected:
			GameManager.add_flag("mail_read:" + selected)
			action(self, "‹   " + tr("OS_INBOX"), _select.bind("")).size_flags_horizontal = SIZE_SHRINK_BEGIN
			var sheet := column(panel(list_body(), P.OS_PAPER, 22), 14)
			label(sheet, message.get_title(), 22, true, P.OS_INK, true)
			label(sheet, message.get_author() + "    " + message.date, 18, true, P.OS_MUTED)
			label(sheet, message.get_body(), 19, false, P.OS_INK, true)
			return
	selected = ""
	heading(self, tr("OS_INBOX"))
	var body := list_body()
	if messages.is_empty():
		label(panel(body, P.OS_PAPER, 20), tr("OS_EMPTY"))
	for message in messages:
		var status := tr("OS_READ" if GameManager.has_flag("mail_read:" + message.id) else "OS_UNREAD")
		var text := "%s    /    %s    %s\n%s" % [status, message.get_author(), message.date, message.get_title()]
		action(body, text, _select.bind(message.id), "document").alignment = HORIZONTAL_ALIGNMENT_LEFT


func _select(id: String) -> void:
	selected = id
	refresh()
