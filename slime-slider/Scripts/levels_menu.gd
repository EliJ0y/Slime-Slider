extends Control

@onready var grid_container: GridContainer = $Control/GridContainer
var page = 1
var pages = 2
var levels_per_page = 24
var total_levels = 30

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pages = ceili(total_levels / float(levels_per_page))
	for button in grid_container.get_children():
		button.pressed.connect(on_level_pressed.bind(button))
	update_page()

func on_level_pressed(button: Button):
	var path = "res://Scenes/Levels/level_" + button.text + ".tscn"
	get_tree().change_scene_to_file(path)

func update_page():
	var buttons = grid_container.get_children()
	for i in buttons.size():
		var level_number  = (page - 1) * levels_per_page + i + 1
		buttons[i].text = str(level_number)
		buttons[i].disabled = level_number > LevelHighscores.current_level
		buttons[i].visible = level_number <= total_levels
	$"Control/Previous Page Button".visible = page > 1
	$"Control/Next Page Button".visible = page < pages

func _on_previous_page_button_pressed() -> void:
	page = max(1, page - 1)
	update_page()

func _on_next_page_button_pressed() -> void:
	page = min(page + 1, pages)
	update_page()
