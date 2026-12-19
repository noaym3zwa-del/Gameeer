extends Node3D

## Authoritative 1v1 match shell.
## The shooter sends an RPC hit event; the victim owns damage and round state.

const Player = preload("res://scripts/game/player.gd")
const HUD = preload("res://scripts/game/hud.gd")

var local_player: CharacterBody3D
var remote_player: CharacterBody3D
var hud: HUD
var local_ready := false
var round_started := false
var round_wins := 0
var opponent_wins := 0
var state_timer := 0.0

func _ready() -> void:
	_build_arena()
	local_player = Player.new()
	local_player.name = "LocalPlayer"
	local_player.is_local = true
	local_player.position = Vector3(0, 1.05, -11)
	add_child(local_player)

	remote_player = Player.new()
	remote_player.name = "RemotePlayer"
	remote_player.is_local = false
	remote_player.position = Vector3(0, 1.05, 11)
	add_child(remote_player)

	hud = HUD.new()
	add_child(hud)
	hud.fire_pressed.connect(local_player.request_fire)
	hud.reload_pressed.connect(local_player.request_reload)
	hud.jump_pressed.connect(local_player.request_jump)
	hud.crouch_pressed.connect(local_player.request_crouch)
	hud.prone_pressed.connect(local_player.request_prone)
	hud.ads_pressed.connect(local_player.request_ads)
	hud.gloo_pressed.connect(local_player.request_gloo_wall)
	hud.medkit_pressed.connect(local_player.request_medkit)
	hud.move_changed.connect(local_player.set_move_input)
	hud.camera_dragged.connect(_on_camera_dragged)

	multiplayer.peer_connected.connect(func(_id): rpc_ready_sync())

func _build_arena() -> void:
	var ground := StaticBody3D.new()
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(60, 0.5, 60)
	mesh_instance.mesh = box
	ground.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	collision.shape = shape
	ground.position.y = -0.25
	add_child(ground)
	_build_cover(Vector3(-8, 1.5, -5), Vector3(4, 3, 1))
	_build_cover(Vector3(8, 1.5, 5), Vector3(4, 3, 1))
	_build_cover(Vector3(0, 1.5, 0), Vector3(8, 3, 1))
	for point in [Vector3(-14, 1.5, -14), Vector3(14, 1.5, 14), Vector3(-14, 1.5, 14), Vector3(14, 1.5, -14)]:
		_build_cover(point, Vector3(1, 3, 7))

func _build_cover(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	body.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	body.position = pos
	add_child(body)

func rpc_ready_sync() -> void:
	rpc("rpc_match_ready", true)

@rpc("any_peer", "reliable")
func rpc_match_ready(value: bool) -> void:
	if value:
		hud.set_status("Opponent ready")
		_start_round_if_ready()

func _start_round_if_ready() -> void:
	if not round_started:
		round_started = true
		hud.set_status("Round start")

func _process(delta: float) -> void:
	state_timer += delta
	if state_timer >= 1.0 / 35.0:
		state_timer = 0.0
		if local_player:
			rpc("rpc_remote_state", local_player.position, local_player.rotation.y,
				local_player.camera_pitch if "camera_pitch" in local_player else 0.0,
				local_player.get_health(), local_player.get_armor())
	if local_player:
		hud.update_health(local_player.get_health(), local_player.get_armor())

@rpc("any_peer", "unreliable_ordered")
func rpc_remote_state(pos: Vector3, yaw: float, pitch: float, hp: float, ap: float) -> void:
	if remote_player:
		remote_player.set_remote_snapshot(pos, yaw, pitch, hp, ap)

# Shooter-authoritative ray hit. The victim receives and applies it.
@rpc("any_peer", "reliable")
func rpc_damage(amount: float, headshot: bool, hit_token: int) -> void:
	var shooter_peer := multiplayer.get_remote_sender_id()
	if local_player:
		var applied: float = local_player.apply_damage(amount, headshot)
		rpc_id(shooter_peer, "rpc_damage_result", applied, headshot, hit_token)

@rpc("any_peer", "reliable")
func rpc_damage_result(applied: float, headshot: bool, hit_token: int) -> void:
	hud.show_hit_marker(applied, headshot)
	if local_player and applied > 0.0:
		local_player.flash_damage()

func _on_camera_dragged(delta: Vector2) -> void:
	if local_player:
		local_player.camera_yaw -= delta.x * 0.004
		local_player.camera_pitch = clamp(local_player.camera_pitch - delta.y * 0.004, -1.1, 0.35)
