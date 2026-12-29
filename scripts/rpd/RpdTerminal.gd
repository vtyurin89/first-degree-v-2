extends CanvasLayer
class_name RpdTerminal

const UI := preload("res://scripts/rpd/RpdPage.gd")
const P := preload("res://scripts/ui/UIPalette.gd")
const TABS := ["OS_FILES", "OS_DATABASE", "OS_MEDIA", "OS_MAIL"]
const Archive := preload("res://scripts/rpd/ArchiveView.gd")
const Database := preload("res://scripts/rpd/DatabaseView.gd")
const Mail := preload("res://scripts/rpd/MailView.gd")
const SOUNDS := {"open": "switch", "close": "switch", "tab": "switch", "folder": "switch",
	"document": "switch", "record": "switch", "click": "switch"}

const ANNA_NOTE: DocumentData = preload("res://data/items/chapter1/anna_password_note.tres")
const ACCOUNTS := {
	"anna_computer": {"user": "OS_USER", "navigation": "rpd"},
	"weller_computer": {"user": "OS_WELLER", "password": "lambda98", "navigation": "rpd_weller"},
}

var account := "anna_computer"
var monitor_screen: ShaderMaterial
var _lock: CenterContainer
var _password: LineEdit
var _error: Label
var _login: Button
var _lock_title: Label
var _account_label: Label
var _account_name: Label
var _password_label: Label
var active := 0
var pages: Array[RpdPage] = []
var _tabs: HBoxContainer
var _connection: Label
var _session: Label
var _user: Label
var _exit_button: Button
var _screen: PanelContainer
var _camera: Camera3D
var _fov: float
var _mouse_mode: Input.MouseMode
var _transition: Tween
var _audio := AudioStreamPlayer.new()
var _closing := false


func _ready() -> void:
	name = "RpdTerminal" if account == "anna_computer" else "WellerTerminal"
	layer = 92
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	set_process_input(false)
	add_child(_audio)
	_audio.volume_db = -22
	SaveManager.load_started.connect(_abort)
	LocalizationManager.locale_changed.connect(_translate)
	_update_monitor()


func _locked() -> bool:
	return not GameManager.has_flag("unlocked:" + account)


func _update_monitor() -> void:
	if monitor_screen:
		var display := preload("res://assets/ui/rpd_locked.svg") if _locked() else preload("res://assets/ui/rpd_crt.svg")
		monitor_screen.set_shader_parameter("display", display)


func open(camera: Camera3D) -> void:
	if visible or get_tree().paused or MenuController.has_modal() or SaveManager.is_loading():
		return
	if GameManager.current_state != GameManager.GameState.EXPLORATION_3D:
		return
	_camera = camera
	_fov = camera.fov
	_mouse_mode = Input.mouse_mode
	GameManager.set_state(GameManager.GameState.COMPUTER)
	get_tree().paused = true
	if not _screen:
		_build()
		_restore_navigation()
	_closing = false
	_screen.modulate.a = 0
	show()
	set_process_input(true)
	_show_session()
	_sound("open")
	# Optical zoom only. The camera and collision capsule stay at the interaction point.
	_transition = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_transition.tween_property(camera, "fov", _fov * .68, .38)
	_transition.tween_property(_screen, "modulate:a", 1.0, .18).set_delay(.20)
	_transition.chain().tween_callback(func(): Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif _closing or _transition.is_running():
		get_viewport().set_input_as_handled()


func close() -> void:
	if not visible or _closing:
		return
	_closing = true
	if not _lock.visible:
		_store_navigation()
	_password.clear()
	_sound("close")
	_transition.kill()
	_transition = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_transition.tween_property(_screen, "modulate:a", 0.0, .18)
	_transition.tween_property(_camera, "fov", _fov, .36)
	_transition.chain().tween_callback(_restore)


func _store_navigation() -> void:
	var state := {"active": active, "pages": {}}
	for i in pages.size():
		var page := pages[i]
		var fields := {}
		for key in ["selected", "query", "draft", "folder"]:
			if key in page:
				fields[key] = page.get(key)
		if page is Archive:
			fields["index"] = page._viewer.index
			fields["zoom"] = page._viewer.zoom
		state.pages[TABS[i]] = fields
	GameManager.world_state[ACCOUNTS[account].navigation] = state


func _restore_navigation() -> void:
	var state: Dictionary = GameManager.world_state.get(ACCOUNTS[account].navigation, {})
	active = clampi(state.get("active", 0), 0, pages.size() - 1)
	for i in pages.size():
		var page := pages[i]
		var fields: Dictionary = state.get("pages", {}).get(TABS[i], {})
		for key in ["selected", "query", "draft", "folder"]:
			if fields.has(key) and key in page:
				page.set(key, fields[key])
		if page is Archive:
			page._viewer.index = fields.get("index", 0)
			page._viewer.zoom = fields.get("zoom", 1.0)


func _restore() -> void:
	_password.clear()
	hide()
	set_process_input(false)
	if is_instance_valid(_camera):
		_camera.fov = _fov
	_camera = null
	Input.mouse_mode = _mouse_mode
	get_tree().paused = false
	if GameManager.current_state == GameManager.GameState.COMPUTER:
		GameManager.set_state(GameManager.GameState.EXPLORATION_3D)


func _abort() -> void:
	if visible:
		_transition.kill()
		_restore()


func _exit_tree() -> void:
	_abort()


func _sound(event: String) -> void:
	_audio.stream = AudioManager.menu_stream(SOUNDS.get(event, ""))
	if _audio.stream:
		_audio.play()


func _build() -> void:
	_screen = PanelContainer.new()
	_screen.add_theme_stylebox_override("panel", UI.style(P.OS_FRAME, 12))
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := UI.column(UI.panel(_screen, P.OS_BAR, 5), 0)
	var bar := UI.row(UI.panel(frame, P.OS_BAR, 7), 18)
	UI.label(bar, tr("OS_SYSTEM"), 22, true, P.OS_LIGHT).size_flags_horizontal = UI.FILL
	_user = UI.label(bar, "", 16, true, P.OS_LIGHT)
	_exit_button = UI.button(bar, "×", close, P.OS_ALERT, P.OS_LIGHT, 30)
	_exit_button.name = "Close"
	_tabs = UI.row(frame, 5)
	var workspace := UI.panel(frame, P.OS_DESK, 21)
	workspace.size_flags_vertical = UI.FILL
	_build_lock(workspace)
	var mail := Mail.new()
	mail.personal_inbox = account == "anna_computer"
	pages = [Archive.new("files"), Database.new(), Archive.new("media"), mail]
	for page in pages:
		page.hide()
		workspace.add_child(page)
		page.cue.connect(_sound)
	var status := UI.row(UI.panel(frame, P.OS_TAB, 6), 9)
	UI.label(status, " ●", 14, true, P.OS_POWER)
	_connection = UI.label(status, "", 15, true, P.OS_LIGHT)
	_connection.size_flags_horizontal = UI.FILL
	_session = UI.label(status, "", 15, false, P.OS_LIGHT)
	for i in TABS.size():
		var tab := UI.button(_tabs, "", _select.bind(i), P.OS_TAB, P.OS_LIGHT, 46)
		tab.size_flags_horizontal = UI.FILL
		tab.add_theme_font_size_override("font_size", 19)
	_translate(LocalizationManager.current_locale)


func _translate(_locale: String) -> void:
	if not _screen:
		return
	_connection.text = tr("OS_CONNECTED")
	_session.text = tr("OS_LOCKED" if _lock.visible else "OS_SESSION") + "  "
	_user.text = tr(ACCOUNTS[account].user)
	_account_name.text = _user.text
	_lock_title.text = tr("OS_LOCK_TITLE")
	_account_label.text = tr("OS_ACCOUNT")
	_password_label.text = tr("OS_PASSWORD")
	_login.text = tr("OS_LOGIN")
	_error.text = tr("OS_INCORRECT")
	_exit_button.tooltip_text = tr("OS_EXIT")
	for i in TABS.size():
		_tabs.get_child(i).text = tr(TABS[i])
	if visible and not _lock.visible:
		_select(active, false)


func _build_lock(workspace: Control) -> void:
	_lock = CenterContainer.new()
	workspace.add_child(_lock)
	var dialog := UI.column(UI.panel(_lock, P.OS_BAR, 2), 0)
	_lock_title = UI.label(UI.panel(dialog, P.OS_BAR, 10), "", 21, true, P.OS_LIGHT)
	var content := UI.row(UI.panel(dialog, P.OS_PAPER, 22), 24)
	var icon := TextureRect.new()
	icon.texture = preload("res://assets/ui/rpd_lock.svg")
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	content.add_child(icon)
	var form := UI.column(content, 14)
	var fields := GridContainer.new()
	fields.columns = 2
	fields.add_theme_constant_override("h_separation", 18)
	fields.add_theme_constant_override("v_separation", 12)
	form.add_child(fields)
	_account_label = UI.label(fields, "", 18, true)
	_account_name = UI.label(fields, "", 18, true)
	_password_label = UI.label(fields, "", 18, true)
	_password = LineEdit.new()
	_password.secret = false
	_password.max_length = 64
	_password.custom_minimum_size = Vector2(242, 34)
	_password.add_theme_stylebox_override("normal", UI.style(P.OS_LIGHT, 5, true))
	_password.add_theme_color_override("font_color", P.OS_INK)
	_password.add_theme_color_override("caret_color", P.OS_INK)
	fields.add_child(_password)
	_password.text_submitted.connect(func(_value): _unlock())
	_password.text_changed.connect(func(_value): _error.hide())
	var actions := UI.row(form)
	_error = UI.label(actions, "", 16, true, P.OS_ALERT)
	actions.add_spacer(false)
	_login = UI.button(actions, "", _unlock, P.OS_BAR, P.OS_LIGHT)
	_login.custom_minimum_size.x = 108


func _show_session() -> void:
	var locked := _locked()
	_lock.visible = locked
	_tabs.visible = not locked
	_session.text = tr("OS_LOCKED" if locked else "OS_SESSION") + "  "
	_password.clear()
	_error.hide()
	if locked:
		for page in pages:
			page.hide()
		_password.grab_focus()
	else:
		_select(active, false)


func _unlock() -> void:
	if not visible or not _lock.visible or _closing:
		return
	var expected: String = ANNA_NOTE.pages[0].body if account == "anna_computer" else ACCOUNTS[account].password
	if _password.text.nocasecmp_to(expected) != 0:
		_password.clear()
		_error.show()
		_password.grab_focus()
		return
	GameManager.add_flag("unlocked:" + account)
	_update_monitor()
	_sound("click")
	_show_session()


func _select(index: int, play_sound := true) -> void:
	if _lock.visible:
		return
	if play_sound:
		_sound("tab")
	active = index
	for i in pages.size():
		pages[i].visible = i == active
		var tab := _tabs.get_child(i) as Button
		var bg := P.OS_DESK if i == active else P.OS_TAB
		for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			tab.add_theme_stylebox_override(state, UI.style(bg.lightened(.08) if state == "hover" else bg))
			tab.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", P.OS_INK if i == active else P.OS_LIGHT)
	pages[active].refresh()
