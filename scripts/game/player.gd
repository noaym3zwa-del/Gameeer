extends CharacterBody3D

## Third-person CharacterBody3D controller.
## Local state is predicted immediately; remote state is interpolated by snapshots.

signal health_changed(hp: float, ap: float)

const SPEED := 6.5
const SPRINT_SPEED := 9.5
const JUMP_VELOCITY := 7.0
const GRAVITY := 20.0

var is_local := true
var hp := 200.0
var ap := 100.0
var camera_yaw := 0.0
var camera_pitch := -0.45
var fire_timer := 0.0
var reload_timer := 0.0
var crouched := false
var prone := false
var ads := false
var medkit_timer := 0.0
var invulnerable := false
var remote_snapshot_pos := Vector3.ZERO
var remote_snapshot_yaw := 0.0
var remote_snapshot_pitch := 0.0
var remote_snapshots: Array[Dictionary] = []
var weapon_index := 0
var weapon_ammo := [30, 5, 12]
var weapon_capacity := [30, 5, 12]
var weapon_damage := [24.0, 18.0, 20.0]
var weapon_fire_interval := [0.09, 0.85, 0.35]

var move_input := Vector2.ZERO
var joystick: Node
var camera: Camera3D
var spring_arm: SpringArm3D
var aim_ray: RayCast3D

func _ready() -> void:
	remote_snapshot_pos = position
	if is_local:
		_build_local_parts()
		_build_visual()
	else:
		_build_visual()
		collision_layer = 2
		collision_mask = 1

func _build_visual() -> void:
	var mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.42
	capsule.height = 1.8
	mesh.mesh = capsule
	mesh.position.y = 0.9
	add_child(mesh)

func _build_local_parts() -> void:
	spring_arm = SpringArm3D.new()
	spring_arm.spring_length = 4.2
	spring_arm.position = Vector3(0, 1.7, 0)
	spring_arm.rotation.x = camera_pitch
	add_child(spring_arm)
	camera = Camera3D.new()
	spring_arm.add_child(camera)
	aim_ray = RayCast3D.new()
	aim_ray.target_position = Vector3(0, 0, -80)
	aim_ray.collision_mask = 1
	camera.add_child(aim_ray)

func _physics_process(delta: float) -> void:
	fire_timer -= delta
	var was_reloading := reload_timer > 0.0
	reload_timer -= delta
	if was_reloading and reload_timer <= 0.0:
		weapon_ammo[weapon_index] = weapon_capacity[weapon_index]
	if reload_timer < -0.001:
		reload_timer = 0.0
	if weapon_ammo[weapon_index] > weapon_capacity[weapon_index]:
		weapon_ammo[weapon_index] = weapon_capacity[weapon_index]
	if is_local:
		_process_local(delta)
	else:
		_process_remote(delta)

func _process_local(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var direction := Vector3.ZERO
	direction.x = move_input.x
	direction.z = move_input.y
	direction = direction.rotated(Vector3.UP, camera_yaw).normalized()
	var speed := SPRINT_SPEED if move_input.length() > 0.88 else SPEED
	if crouched or prone:
		speed *= 0.45
	if direction:
		velocity.x = move_toward(velocity.x, direction.x * speed, 12.0 * delta)
		velocity.z = move_toward(velocity.z, direction.z * speed, 12.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)

	if crouched:
		rotation.y = lerp_angle(rotation.y, camera_yaw, 10.0 * delta)
	elif direction:
		var target_yaw := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 12.0 * delta)
	move_and_slide()

	if spring_arm:
		spring_arm.rotation.x = lerp(spring_arm.rotation.x, camera_pitch, 12.0 * delta)

	if medkit_timer > 0.0:
		medkit_timer -= delta
		if medkit_timer <= 0.0:
			hp = min(200.0, hp + 50.0)
			health_changed.emit(hp, ap)

func _process_remote(delta: float) -> void:
	if remote_snapshots.is_empty():
		return
	var target: Dictionary = remote_snapshots.back()
	position = position.lerp(target.pos, 1.0 - exp(-15.0 * delta))
	rotation.y = lerp_angle(rotation.y, target.yaw, 1.0 - exp(-15.0 * delta))
	camera_pitch = target.pitch

func set_remote_snapshot(pos: Vector3, yaw: float, pitch: float, remote_hp: float, remote_ap: float) -> void:
	hp = remote_hp
	ap = remote_ap
	remote_snapshots.append({"pos": pos, "yaw": yaw, "pitch": pitch})
	if remote_snapshots.size() > 4:
		remote_snapshots.pop_front()

func set_move_input(input: Vector2) -> void:
	move_input = input

func request_jump() -> void:
	if is_local and is_on_floor():
		velocity.y = JUMP_VELOCITY

func request_crouch() -> void:
	crouched = not crouched
	prone = false

func request_prone() -> void:
	prone = not prone
	crouched = false

func request_ads(enabled: bool = true) -> void:
	ads = enabled
	if spring_arm:
		spring_arm.spring_length = 2.0 if ads else 4.2

func request_fire() -> void:
	if not is_local or fire_timer > 0.0 or reload_timer > 0.0:
		return
	if weapon_ammo[weapon_index] <= 0:
		request_reload()
		return
	weapon_ammo[weapon_index] -= 1
	fire_timer = weapon_fire_interval[weapon_index]
	if camera:
		var origin := camera.global_position
		var direction := -camera.global_transform.basis.z
		var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 80.0)
		query.collision_mask = 2
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit:
			var headshot: bool = hit.position.y > hit.collider.global_position.y + 1.15
			var amount: float = weapon_damage[weapon_index] * (1.8 if headshot else 1.0)
			var victim_peer := 1 if multiplayer.get_unique_id() != 1 else 2
			get_parent().rpc_id(victim_peer, "rpc_damage", amount, headshot, Time.get_ticks_msec())

func request_reload() -> void:
	if reload_timer <= 0.0 and weapon_ammo[weapon_index] < weapon_capacity[weapon_index]:
		reload_timer = 1.6

func request_gloo_wall() -> void:
	if not is_local:
		return
	var wall := preload("res://scripts/game/gloo_wall.gd").new()
	wall.position = position + (-transform.basis.z * 2.0)
	get_parent().add_child(wall)

func request_medkit() -> void:
	if crouched or prone:
		medkit_timer = 3.0

func apply_damage(amount: float, headshot: bool) -> float:
	var applied: float = amount
	if ap > 0.0:
		var armor_absorb: float = minf(ap, amount * 0.65)
		ap -= armor_absorb
		applied -= armor_absorb
	hp = max(0.0, hp - applied)
	health_changed.emit(hp, ap)
	if hp <= 0.0:
		get_parent().rpc("rpc_round_dead")
	return applied

func flash_damage() -> void:
	# Visual feedback is owned by the HUD until a player mesh material is added.
	await get_tree().create_timer(0.12).timeout

func get_health() -> float:
	return hp

func get_armor() -> float:
	return ap
