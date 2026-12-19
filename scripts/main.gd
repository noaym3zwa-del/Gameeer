extends Node

## Root scene: owns the menu, lobby, arena and settings.

const LobbyManager = preload("res://scripts/network/lobby_manager.gd")
const MatchManager = preload("res://scripts/game/match_manager.gd")

var lobby: LobbyManager
var match_manager: MatchManager
var ui: Control

func _ready() -> void:
	lobby = LobbyManager.new()
	add_child(lobby)
	lobby.connected_to_peer.connect(_on_peer_connected)
	lobby.peer_disconnected.connect(_on_peer_disconnected)
	lobby.discovery_status.connect(_on_discovery_status)
	_build_ui()

func _build_ui() -> void:
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ui)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-220, -250)
	panel.size = Vector2(440, 500)
	ui.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	var title := Label.new()
	title.text = "HOTSPOT 1v1"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	box.add_child(title)

	var status := Label.new()
	status.name = "Status"
	status.text = "HOST & JOIN - LOCAL ONLY"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(status)

	var host := Button.new()
	host.text = "Create room (Host)"
	host.pressed.connect(lobby.start_host)
	box.add_child(host)

	var join := Button.new()
	join.text = "Find room (Join)"
	join.pressed.connect(lobby.start_join)
	box.add_child(join)

	var ready := Button.new()
	ready.name = "Ready"
	ready.text = "READY"
	ready.disabled = true
	ready.pressed.connect(lobby.set_ready)
	box.add_child(ready)

	var settings_title := Label.new()
	settings_title.text = "Settings"
	box.add_child(settings_title)

	for item in [["General", "0.5", "3.0"], ["Red Dot", "0.5", "3.0"], ["2x", "0.5", "3.0"], ["4x", "0.5", "3.0"]]:
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = item[0]
		label.custom_minimum_size.x = 110
		var slider := HSlider.new()
		slider.name = item[0].replace(" ", "_")
		slider.min_value = float(item[1])
		slider.max_value = float(item[2])
		slider.value = 1.0
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		row.add_child(slider)
		box.add_child(row)

func _on_discovery_status(text: String) -> void:
	_set_status(text)

func _set_status(text: String) -> void:
	var status := ui.find_child("Status", true, false) as Label
	if status:
		status.text = text

func _on_peer_connected(peer_id: int, is_host: bool) -> void:
	_set_status("Opponent connected")
	ui.find_child("Ready", true, false).disabled = false

func _on_peer_disconnected(_peer_id: int) -> void:
	_set_status("Opponent disconnected")
	_stop_match()

func _start_match() -> void:
	ui.visible = false
	match_manager = MatchManager.new()
	add_child(match_manager)

func _stop_match() -> void:
	if match_manager:
		match_manager.queue_free()
		match_manager = null
	ui.visible = true
