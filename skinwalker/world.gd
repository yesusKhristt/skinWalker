# World.gd
extends Node3D

func _ready():
	capture_mouse()
	pass  # Useful later for things like game state, time, level changes, etc.

func _unhandled_input(_event: InputEvent) -> void:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		capture_mouse()
	elif Input.is_action_just_pressed("exit"):
		release_mouse()


func capture_mouse() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	Global.mouse_captured = true

func release_mouse() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	Global.mouse_captured = false
