extends Node2D

@onready var grid_container: GridContainer = $Control/GridContainer
var page = 1
var pages = 2
var levels_per_page = 28

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var buttons = grid_container.get_children()
	for i in buttons.size():
		buttons[i].pressed.connect(on_level_pressed.bind(i + 1))

func on_level_pressed(level_number: int):
	var path = "res://Scenes/Levels/level_" + str(level_number) + ".tscn"
	get_tree().change_scene_to_file(path)

func _on_previous_page_button_pressed() -> void:
	if page < 1:
		return 
	if page == 1:
		visible = false
	else:
		visible = true
	page -= 1

func _on_next_page_button_pressed() -> void:
	if page < pages.size():
		page += 1
	else:
		return
