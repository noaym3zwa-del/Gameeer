extends Control

signal fire_pressed
signal reload_pressed
signal jump_pressed
signal crouch_pressed
signal prone_pressed
signal ads_pressed(enabled: bool)
signal gloo_pressed
signal medkit_pressed
signal move_changed(value: Vector2)
signal camera_dragged(delta: Vector2)

var status_label: Label
var health_bar: ProgressBar
var armor_bar: ProgressBar

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_status()
	_build_touch_controls()
	_build_joystick()
	mouse_filter = Control.MOUSE_FILTER_PASS

func _build_status() -> void:
	status_label = Label.new()
	status_label.text = "HOTSPOT 1v1 (LOCAL)"
	status_label.position = Vector2(20, 18)
	status_label.add_theme_font_size_override("font_size", 20)
	add_child(status_label)
	health_bar = ProgressBar.new()
	health_bar.max_value = 200
	health_bar.value = 200
	health_bar.position = Vector2(20, 50)
	health_bar.size = Vector2(260, 22)
	add_child(health_bar)
	armor_bar = ProgressBar.new()
	armor_bar.max_value = 100
	armor_bar.value = 100
	armor_bar.position = Vector2(20, 78)
	armor_bar.size = Vector2(260, 18)
	add_child(armor_bar)

func _button(text: String, pos: Vector2, size: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.position = pos
	button.size = size
	add_child(button)
	return button

func _build_touch_controls() -> void:
	_button("FIRE", Vector2(1120, 500), Vector2(130, 130)).pressed.connect(func(): fire_pressed.emit())
	_button("JUMP", Vector2(990, 470), Vector2(100, 100)).pressed.connect(func(): jump_pressed.emit())
	_button("CROUCH", Vector2(990, 585), Vector2(100, 62)).pressed.connect(func(): crouch_pressed.emit())
	_button("PRONE", Vector2(870, 585), Vector2(100, 62)).pressed.connect(func(): prone_pressed.emit())
	_button("ADS", Vector2(870, 470), Vector2(100, 100)).pressed.connect(func(): ads_pressed.emit(true))
	_button("RELOAD", Vector2(760, 585), Vector2(100, 62)).pressed.connect(func(): reload_pressed.emit())
	_button("GLOO", Vector2(640, 585), Vector2(100, 62)).pressed.connect(func(): gloo_pressed.emit())
	_button("MEDKIT", Vector2(520, 585), Vector2(100, 62)).pressed.connect(func(): medkit_pressed.emit())

func _build_joystick() -> void:
	var base := Control.new()
	base.name = "Joystick"
	base.position = Vector2(70, 430)
	base.size = Vector2(220, 220)
	add_child(base)
	var knob := Button.new()
	knob.name = "Knob"
	knob.text = ""
	knob.position = Vector2(85, 85)
	knob.size = Vector2(50, 50)
	base.add_child(knob)
	base.gui_input.connect(func(event: InputEvent):
		if event is InputEventScreenDrag or event is InputEventScreenTouch:
			var pos: Vector2 = event.position
			if event is InputEventScreenTouch and not event.pressed:
				move_changed.emit(Vector2.ZERO)
				knob.position = Vector2(85, 85)
				return
			var center := base.size * 0.5
			var value: Vector2 = (pos - center).limit_length(90.0)
			knob.position = center - Vector2(25, 25) + value
			move_changed.emit(Vector2(value.x / 90.0, value.y / 90.0))
	)

	base.gui_input.connect(func(event: InputEvent):
		if event is InputEventScreenDrag:
			camera_dragged.emit(event.relative)
	)

func set_status(text: String) -> void:
	status_label.text = text

func update_health(hp: float, ap: float) -> void:
	health_bar.value = hp
	armor_bar.value = ap

func show_hit_marker(amount: float, headshot: bool) -> void:
	status_label.text = ("HEADSHOT -" if headshot else "HIT -") + str(round(amount))
