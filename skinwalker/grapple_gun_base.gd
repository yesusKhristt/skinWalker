var PlayerScene = load("res://grapple_gun_hook.tscn")
var hook = PlayerScene.instantiate()
@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var raycast: RayCast3D = RayCast3D.new()
@export var rope_speed: float = 100.0
@export var grapple_range: float = 200.0

func _ready():
	raycast.enabled = true
	raycast.target_position = Vector3.FORWARD * grapple_range
	add_child(raycast)

func attempt_grapple():
	raycast.force_raycast_update()
	if raycast.is_colliding():
		var hit = raycast.get_collision_point()
		var dist = hit.distance_to(get_parent().global_transform.origin)
		if dist <= grapple_range:
			anim_player.play("throw")
			hook.launch_to(hit, dist / rope_speed)
