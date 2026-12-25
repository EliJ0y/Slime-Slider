extends Resource

class_name levels_resource

@export_file(".tscn") var next_level_path: String
@export var glow_time: float
@export var pick_glow_interval: float
@export var level_time: float

@export var general_matches: int
@export var green_matches: int
@export var blue_matches: int
@export var yellow_matches: int
@export var red_matches: int
@export var purple_matches: int

@export var grid_columns: int
@export var grid_rows: int
@export var cell_size: int = 64
@export var start_spawn_x: int
@export var start_spawn_y: int

@export var number_of_melting_slimes: int = 0
@export var number_of_melting_slimes_spawning: int = 0
@export var matches_before_melting_slimes_spawn: int = 0
@export var melting_slimes: Array[Vector2i] = []
@export var nonreform_matches_before_spreading: int = 0

@export var new_mechanic_title: String = ""
@export var new_mechanic_info: String = ""
