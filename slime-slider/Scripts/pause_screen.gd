extends Node2D

signal level_paused(is_paused: bool)
var paused = false

func _ready() -> void:
	visible = false

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("ui_cancel"):
		pause_level()

func pause_level():
	if paused:
		paused = false
		visible = false
	else:
		paused = true
		visible = true
	level_paused.emit(paused)

func _on_restart_button_pressed() -> void:
	get_tree().reload_current_scene() 

func _on_levels_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/UI/levels_menu.tscn")
