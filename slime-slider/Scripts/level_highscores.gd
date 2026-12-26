extends Node

const save_path = "user://highscores.cfg"
var completed_levels: Dictionary = {}
var level_highscores: Dictionary = {}
var current_level = 1

func _ready() -> void:
	load_highscores()

func get_highscores(level: String) -> int:
	#get the highscore for a specific level
	return level_highscores.get(level, 0)

func increase_highscore(level: String, extra_matches: int) -> bool:
	if extra_matches > get_highscores(level):
		level_highscores[level] = extra_matches
		save_highscores()
		return true
	else:
		return false

func save_highscores():
	var config_file = ConfigFile.new()
	config_file.set_value("progress", "current_level", current_level)
	for level in level_highscores:
		config_file.set_value("level_highscores", level, level_highscores[level])
	for level in completed_levels:
		config_file.set_value("completed_levels", level, completed_levels[level])
	config_file.save(save_path)

func load_highscores():
	var config_file = ConfigFile.new()
	if config_file.load(save_path) != OK:
		return
	current_level = config_file.get_value("progress", "current_level", 1)
	for level in config_file.get_section_keys("level_highscores"):
		level_highscores[level] = config_file.get_value("level_highscores", level)
	for level in config_file.get_section_keys("completed_levels"):
		completed_levels[level] = config_file.get_value("completed_levels", level, false)

func unlock_next_level(completed_level: int):
	if completed_level == current_level:
		current_level += 1
		save_highscores()
