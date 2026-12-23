extends CanvasLayer

signal level_paused(is_paused: bool)
@onready var control: Control = $Control
@onready var escape_button: TextureButton = $"Escape Button"
@onready var settings: Control = $Settings
var paused = false
var settings_open = false

func _ready() -> void:
	visible = true
	control.visible = false

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("ui_cancel") and !settings_open:
		pause_level()
	elif Input.is_action_just_pressed("ui_cancel") and settings_open:
		close_settings()

func pause_level():
	if paused:
		paused = false
		control.visible = false
		escape_button.visible = true
	else:
		paused = true
		control.visible = true
		escape_button.visible = false
	level_paused.emit(paused)

func close_settings():
	control.visible = true
	settings_open = false
	settings.visible = false

func _on_escape_button_pressed() -> void:
	if settings_open:
		close_settings()
	else:
		pause_level()

func _on_resume_button_pressed() -> void:
	pause_level()

func _on_restart_button_pressed() -> void:
	get_tree().reload_current_scene() 

func _on_levels_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/UI/levels_menu.tscn")

func _on_settings_pressed() -> void:
	control.visible = false
	settings_open = true
	settings.visible = true
