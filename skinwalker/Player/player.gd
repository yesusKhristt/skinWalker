class_name Player extends CharacterBody3D

@export_range(1, 35, 1) var speed: float = 10 # m/s
@export_range(10, 400, 1) var acceleration: float = 100 # m/s^2

@export_range(0.1, 3.0, 0.1) var jump_height: float = 1 # m
@export_range(0.1, 3.0, 0.1, "or_greater") var camera_sens: float = 1

# Boost
var is_boosting: bool = false
var boost_timer := Timer.new()
@export var boost_multiplier: float = 10.0
@export var boost_duration: float = 1.0 # seconds

# Grapple
var is_grappling: bool = false
var grapple_target: Vector3
var grapple_speed: float = 50.0
var momentum: float = 0.0
const GRAPPLE_RANGE: float = 200.0
var grapple_delay_timer := Timer.new()
@export var rope_speed: float = 100.0  # meters per second (how fast rope travels)
@onready var raycast := RayCast3D.new()
@onready var hook_ray: RayCast3D = $grappleGunHook/HookRay

var jumping: bool = false

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var move_dir: Vector2 # Input direction for movement
var look_dir: Vector2 # Input direction for look/aim

var walk_vel: Vector3 # Walking velocity 
var grav_vel: Vector3 # Gravity velocity 
var jump_vel: Vector3 # Jumping velocity
var momentum_vel: Vector3
var grapple_release_dir: Vector3 = Vector3.ZERO

@onready var camera: Camera3D = $Camera

@onready var grapple_hook: Node3D = $grappleGunHook

@onready var hook_anim: AnimationPlayer = $Camera/grappleGunBase/AnimationPlayer




var hook_direction: Vector3 = Vector3.ZERO
var hook_speed: float = 10.0
var is_hook_shooting: bool = false
var hook_home_position: Vector3



func _ready() -> void:
	# Speed boost timer
	boost_timer.wait_time = boost_duration
	boost_timer.one_shot = true
	boost_timer.timeout.connect(end_boost)
	add_child(boost_timer)

	# Raycast for grappling
	raycast.enabled = true
	raycast.target_position = Vector3.FORWARD * GRAPPLE_RANGE
	camera.add_child(raycast)
	grapple_delay_timer.one_shot = true
	grapple_delay_timer.timeout.connect(start_grapple_pull)
	add_child(grapple_delay_timer)
	hook_home_position = grapple_hook.global_transform.origin
	



func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		look_dir = event.relative * 0.001
		if Global.mouse_captured: _rotate_camera()

func _physics_process(delta: float) -> void:
	

	if Input.is_action_just_pressed(&"jump"):
		jumping = true

	if Input.is_action_just_pressed(&"sprint") and not is_boosting:
		start_boost()

	if Input.is_action_just_pressed(&"grapple") and not is_grappling:
		attempt_grapple()

	if Global.mouse_captured:
		_handle_joypad_camera_rotation(delta)
		
		
	if is_hook_shooting:
		if hook_ray.is_colliding():
			print("Hook hit something!")
			is_hook_shooting = false
			grapple_target = hook_ray.get_collision_point()
		else:
			var move = hook_direction * hook_speed * delta
			grapple_hook.translate(move)
			print("Hook Location", grapple_hook.global_transform.origin)

	if is_grappling:
		handle_grapple(delta)
	else:
		velocity = walk_func(delta) + gravity_func(delta) + jump_func(delta) + grapple_momentum(delta)
		move_and_slide()
		
	##if not is_grappling and not is_hook_shooting:
		##var return_dir = (hook_home_position - grapple_hook.global_transform.origin)
		##if return_dir.length() > 0.1:
			##grapple_hook.translate(return_dir.normalized() * hook_speed * delta)
		##else:
			##grapple_hook.global_transform.origin = hook_home_position
			##grapple_hook.visible = false

	
	




func start_boost():
	is_boosting = true
	speed *= boost_multiplier
	boost_timer.start()

func end_boost():
	is_boosting = false
	speed /= boost_multiplier

func attempt_grapple():
	raycast.force_raycast_update()
	if raycast.is_colliding():
		var hit_point = raycast.get_collision_point()
		print("Ray Collided to:", hit_point)
		var dist = hit_point.distance_to(global_transform.origin)
		if dist <= GRAPPLE_RANGE:
			grapple_target = hit_point
			var delay = dist / rope_speed
			grapple_delay_timer.start(delay)
			hook_anim.play("throw") 
			shoot_grapple_to(grapple_target)
			#_show_grapple_rope_effect(grapple_target) # Optional visual effect

func shoot_grapple_to(target_pos: Vector3) -> void:
	# Start the hook at the gun muzzle or camera
	var launch_origin = camera.global_transform.origin + camera.global_transform.basis.z * -1.0
	grapple_hook.global_transform.origin = launch_origin
	# Use cached origin instead of unstable one
	hook_direction = (grapple_target - grapple_hook.global_transform.origin).normalized()

	is_hook_shooting = true

	print("Firing hook to:", target_pos)
	print("Direction:", hook_direction)



func start_grapple_pull():
	is_grappling = true
	jump_vel = Vector3.ZERO
	walk_vel = Vector3.ZERO
	grav_vel = Vector3.ZERO

func handle_grapple(delta: float):
	# If player lets go of grapple key, stop grappling but keep velocity
	if not Input.is_action_pressed(&"grapple"):
		grapple_release_dir = velocity.normalized()
		momentum = grapple_speed
		is_grappling = false
		return

	var to_target = grapple_target - global_transform.origin
	grapple_hook.visible = true
	hook_anim.play("pull") 


	# If close to target, stop pulling but still "hang"
	if to_target.length() < 1.0:
		velocity = Vector3.ZERO
		###print("Arrived Location:", global_transform.origin)
		return

	# Move toward target
	var dir = to_target.normalized()
	velocity = (dir * grapple_speed) + jump_func(delta) 
	move_and_slide()

func grapple_momentum(delta: float) -> Vector3:
	if momentum > 0:
		momentum = max(momentum - 20 * delta, 0)
		momentum_vel = grapple_release_dir * momentum
		momentum_vel.y = grapple_release_dir.y * momentum * 0.3
	else:
		momentum_vel = Vector3.ZERO

	return momentum_vel

func _rotate_camera(sens_mod: float = 1.0) -> void:
	camera.rotation.y -= look_dir.x * camera_sens * sens_mod
	camera.rotation.x = clamp(camera.rotation.x - look_dir.y * camera_sens * sens_mod, -1.5, 1.5)
	grapple_hook.rotation.y -= look_dir.x * camera_sens * sens_mod
	grapple_hook.rotation.x = clamp(camera.rotation.x - look_dir.y * camera_sens * sens_mod, -1.5, 1.5)

func _handle_joypad_camera_rotation(delta: float, sens_mod: float = 1.0) -> void:
	var joypad_dir: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if joypad_dir.length() > 0:
		look_dir += joypad_dir * delta
		_rotate_camera(sens_mod)
		look_dir = Vector2.ZERO

func walk_func(delta: float) -> Vector3:
	move_dir = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_backwards")
	var _forward: Vector3 = camera.global_transform.basis * Vector3(move_dir.x, 0, move_dir.y)
	var walk_dir: Vector3 = Vector3(_forward.x, 0, _forward.z).normalized()
	walk_vel = walk_vel.move_toward(walk_dir * speed * move_dir.length(), acceleration * delta)
	return walk_vel



func gravity_func(delta: float) -> Vector3:
	grav_vel = Vector3.ZERO if is_on_floor() else grav_vel.move_toward(Vector3(0, velocity.y - gravity, 0), gravity * delta)
	return grav_vel

func jump_func(delta: float) -> Vector3:
	if jumping:
		if is_on_floor():
			jump_vel = Vector3(0, sqrt(4 * jump_height * gravity), 0)
		if is_grappling:
			jump_vel = Vector3(0, sqrt(10 * jump_height * gravity), 0)
			grapple_release_dir = velocity.normalized()
			momentum = grapple_speed
			is_grappling = false
		jumping = false
		return jump_vel
	jump_vel = Vector3.ZERO if is_on_floor() or is_on_ceiling_only() else jump_vel.move_toward(Vector3.ZERO, gravity * delta)
	return jump_vel
	
	
	
