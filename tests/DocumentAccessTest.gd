extends Node

var station := preload("res://scenes/world/PoliceStationFloor.tscn").instantiate()
var failed := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	add_child(station)
	await get_tree().physics_frame
	await _drawer()
	_documents()
	var initial := GameManager.capture_state()
	var original_locale := TranslationServer.get_locale()
	TranslationServer.set_locale("ru")
	var anna_password: String = RpdTerminal.ANNA_NOTE.pages[0].body
	await _login(station._computer, "lambda98", anna_password.to_lower())
	var anna := GameManager.capture_state()
	TranslationServer.set_locale("en")
	await _login(station._weller_computer, anna_password, "LaMbDa98")
	TranslationServer.set_locale(original_locale)
	check(GameManager.has_flag("unlocked:anna_computer"), "Independent unlocks")
	check(GameManager.world_state.has("rpd_weller"), "Separate Weller navigation")
	GameManager.restore_state(anna)
	check(not GameManager.has_flag("unlocked:weller_computer"), "Restore locked Weller")
	check(GameManager.has_flag("unlocked:anna_computer"), "Restore Anna")
	GameManager.restore_state(initial)
	check(not GameManager.has_flag("unlocked:anna_computer"), "Older save starts locked")
	print("Document access failures: ", failed)
	get_tree().quit(int(failed > 0))


func _drawer() -> void:
	var player: PlayerController3D = station.player
	var drawer: SlidingDrawer = station.get_node("AnnaDesk/Frame/Drawer1/Slide")
	var note: Interactable3D = drawer.contents.get_node("PasswordNote")
	check(not note.can_process(), "Closed drawer")
	player.rotation = Vector3.ZERO
	player.position = drawer.global_position + Vector3(0, 0, .72)
	player.position.y = .031
	drawer.execute_interaction(player)
	await get_tree().create_timer(.45).timeout
	player.head.look_at(note.global_position)
	await get_tree().physics_frame
	check(station._interactor._resolve_target(true) == note, "Reach note inside drawer")
	note.execute_interaction(player)
	var viewer := MenuController._inventory as CaseDocumentViewer
	check(viewer != null and viewer._single.visible and not viewer._tabs.visible, "Standalone note")
	viewer._toggle_transcript()
	check(viewer._leaves[0][0].text == RpdTerminal.ANNA_NOTE.pages[0].body, "Note transcription")
	viewer._toggle_transcript()
	viewer.close()
	check(not get_tree().paused and note.get_parent() == drawer.contents, "Note remains")
	drawer.execute_interaction(player)
	await get_tree().create_timer(.45).timeout
	check(not note.can_process(), "Note disabled when closed")


func _documents() -> void:
	var viewer: CaseDocumentViewer = preload("res://scenes/CaseFileUI.tscn").instantiate()
	add_child(viewer)
	viewer.open_document(CaseDocumentLibrary.load_document("case_4417_c"))
	check(viewer._tabs.visible and not viewer._single.visible, "Folder")
	var doc := DocumentData.from_world(DocumentLibrary.load_document("book_interrogation"))
	doc.pages.append({"body": "Test\n".repeat(90)})
	viewer.open_document(doc)
	check(viewer._leaves.size() > 3 and not viewer._tabs.visible, "Automatic pagination")
	viewer._turn(1)
	viewer.close()
	viewer.open_document(doc)
	check(viewer.spread == 1, "Bookmark")
	viewer.close()
	viewer.queue_free()


func _login(terminal: RpdTerminal, wrong: String, correct: String) -> void:
	var target := station.get_node("Interact_" + terminal.account) as Interactable3D
	var p: PlayerController3D = station.player
	p.rotation = Vector3.ZERO
	p.position = target.global_position + Vector3(-.65, 0, 1.14)
	p.position.y = .031
	p.head.look_at(target.global_position)
	await get_tree().physics_frame
	check(station._interactor._resolve_target(true) == target, "Aim " + terminal.account)
	target.execute_interaction(station.player)
	await get_tree().create_timer(.5).timeout
	check(terminal._lock.visible and not terminal._tabs.visible, "Locked")
	check(terminal._login.text != "OS_LOGIN", "Localization")
	check(terminal._lock.get_child(0).size.x <= terminal._lock.size.x, "Dialog fits")
	check(terminal._password.has_focus(), "Password focus")
	check(not terminal._password.secret, "Visible password input")
	terminal._password.text = wrong
	terminal._password.text_submitted.emit(wrong)
	check(terminal._error.visible and terminal._lock.visible, "Reject other password")
	check(not terminal.pages.any(func(page): return page.visible), "No access on failure")
	terminal._password.text = correct
	if terminal.account == "anna_computer":
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.pressed = true
		get_viewport().push_input(enter)
	else:
		terminal._login.pressed.emit()
	check(terminal._tabs.visible and not terminal._lock.visible, "Correct password")
	check(terminal._password.text.is_empty(), "Clear input")
	terminal._select(3)
	check(terminal.pages[3].personal_inbox == (terminal.account == "anna_computer"), "Mailbox")
	terminal.close()
	await get_tree().create_timer(.45).timeout
	target.execute_interaction(station.player)
	await get_tree().create_timer(.45).timeout
	check(not terminal._lock.visible and terminal.pages[3].visible, "Repeat access")
	terminal.close()
	await get_tree().create_timer(.45).timeout
