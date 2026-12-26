extends Node2D

signal level_won(next_level_path, extra_matches, highscore, new_highscore)
signal level_lost()

@onready var bg_music = preload("res://Audio/Music/bg-music.wav")
@onready var slime_sliding_sfx = preload("res://Audio/SFX/slime-sliding.wav")
@onready var slime_match_sfx = preload("res://Audio/SFX/slime-match.wav")
@onready var ice_clink_sfx = preload("res://Audio/SFX/ice-clink.wav")
@onready var fast_whoosh_sfx = preload("res://Audio/SFX/fast-whoosh.wav")


@export var level_settings: levels_resource
@onready var slimes_parent_node: Node = $"../Slimes"
var slime_prefab = preload("res://Scenes/slime.tscn")

@onready var pause_screen: CanvasLayer = $"../Pause Screen"
var info_screen = preload("res://Scenes/new_mechanic_info.tscn")
var showing_info = false


@onready var colour_match_labels: Dictionary = {
	0: $"../CanvasLayer/Colour Match Goals/Green/Green Matches",
	1: $"../CanvasLayer/Colour Match Goals/Blue/Blue Matches",
	2: $"../CanvasLayer/Colour Match Goals/Yellow/Yellow Matches",
	3: $"../CanvasLayer/Colour Match Goals/Red/Red Matches",
	4: $"../CanvasLayer/Colour Match Goals/Purple/Purple Matches",
}
@onready var colour_goals = {
		0: level_settings.green_matches,
		1: level_settings.blue_matches,
		2: level_settings.yellow_matches,
		3: level_settings.red_matches,
		4: level_settings.purple_matches
	}
var colour_matches_made: Dictionary = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0}


@onready var powerup_animation: CanvasLayer = $"../Power-up Animation"
@onready var sameification_texture = preload("uid://wudyon7726yy")
@onready var time_stop_texture = preload("uid://b8uwjttw46n53")
@onready var slip_n_slide_texture = preload("uid://kygjyo25uws5")
var playing_animation = false


var grid: Array = []
@onready var cell_size = level_settings.cell_size
@onready var start_spawn_x = level_settings.start_spawn_x
@onready var start_spawn_y = level_settings.start_spawn_y

@onready var tile_map_layer: TileMapLayer = $"../TileMapLayer"
var tiles_data: Dictionary = {
	"rock" = Vector2i(19, 23),
	"water" = Vector2i(22,  7)
}
var grid_gaps: Dictionary

var slimes: Array
var controlled_slime
var general_matches_made: int

#need to make a var instead of using level_settings.level_time so that the time can reset properly when you retry
var time_left: float
var level_ended = false
var level_paused = false

var base_fade_time = 0.75
var base_drop_time = 0.5
var base_move_time = 0.2
var fade_time = base_fade_time
var drop_time = base_drop_time
var resolving_slimes = false

var checking_grid = false
var display_checking_delay = 0.5
var display_checking_text = false
var shuffling_grid = false

#powerups need to be reset every level
var powerups: Dictionary = {"sameification": 0, "time_stop": 0, "slip_n_slide": 0}
var time_stopped = false
var time_stop_left = 0.0
var slip_n_slide = false
var speed_multiplier = 1.0

var level: String

var melting_slimes_waiting_to_spawn: int
var matches_since_all_reformed: int
var matches_without_reform = 0


func _ready() -> void:
	level = get_tree().current_scene.scene_file_path.get_file().get_basename()
	GlobalAudio.play_music(bg_music, 5.0)
	time_left = level_settings.level_time
	pause_screen.level_paused.connect(pause)
	melting_slimes_waiting_to_spawn = level_settings.number_of_melting_slimes_spawning
	$"../CanvasLayer/Time Left Value".text = str(time_left)
	$"../CanvasLayer/Objective Label".text = str(level_settings.general_matches) + " Matches Left!"
	$"../CanvasLayer/Highscore".text = "Extra Matches Highscore: " + str(LevelHighscores.get_highscores(level))
	update_colour_goals_ui()
	
	$"../CanvasLayer/Power-ups/Sameification".pressed.connect(use_sameification)
	$"../CanvasLayer/Power-ups/Time Stop".pressed.connect(use_time_stop)
	$"../CanvasLayer/Power-ups/Slip N' Slide".pressed.connect(use_slip_n_slide)
	update_powerups_ui()
	
	#info pop up for new mechanics
	if not LevelHighscores.completed_levels.get(level, false):
		if level_settings.new_mechanic_title != "":
			showing_info = true
			var popup = info_screen.instantiate()
			add_child(popup)
			popup.show_info(level_settings.new_mechanic_title, level_settings.new_mechanic_info)
			await popup.closed
			showing_info = false
	
	find_grid_gaps()
	await spawn_slimes()
	await resolve_matches(false)
	#if the starting grid has no possible matches
	await shuffle_if_stuck()
	
	await wait(1.0)
	pick_glowing_slimes()
	glowing_slime_cycle()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("sameification"):
		use_sameification()
	elif event.is_action_pressed("time_stop"):
		use_time_stop()
	elif event.is_action_pressed("slip_n_slide"):
		use_slip_n_slide()

func update_powerups_ui():
	$"../CanvasLayer/Power-ups/Sameification/Sameification Uses/Number of Uses".text = str(powerups["sameification"])
	$"../CanvasLayer/Power-ups/Time Stop/Time Stop Uses/Number of Uses".text = str(powerups["time_stop"])
	$"../CanvasLayer/Power-ups/Slip N' Slide/Slip N' Slide Uses/Number of Uses".text = str(powerups["slip_n_slide"])

func _process(delta: float) -> void:
	if showing_info:
		return
	if level_ended: 
		return
	
	#pause timer while checking and shuffling grid
	if checking_grid:
		if display_checking_text:
			$"../CanvasLayer/Time Left Value".text = "Checking..."
		return
	if shuffling_grid:
		$"../CanvasLayer/Time Left Value".text = "Shuffling!"
		return
	
	if playing_animation:
		return
	
	if level_paused:
		return
	
	if time_stopped:
		time_stop_left -= delta
		$"../CanvasLayer/Time Left Value".text = "STOPPED: " + str(roundi(time_stop_left))
		if time_stop_left <= 0:
			end_time_stop()
		return
	
	if time_left > 0:
		time_left -= delta
		$"../CanvasLayer/Time Left Value".text = str(roundi(time_left))
		if not general_matches_made >= level_settings.general_matches:
			$"../CanvasLayer/Objective Label".text = str(level_settings.general_matches - general_matches_made) + " Matches Left!"
		elif not colour_goals_met():
			$"../CanvasLayer/Objective Label".text = "Colour Matches Left!"
		elif melting_slimes_left() > 0 or melting_slimes_waiting_to_spawn > 0:
			$"../CanvasLayer/Objective Label".text = str(melting_slimes_left() + melting_slimes_waiting_to_spawn) + " Still Melting!"
		else: 
			$"../CanvasLayer/Objective Label".text = str(general_matches_made - level_settings.general_matches) + " Extra Matches!"
	win_or_lose()


#created so that pressing restart always restarts the levels without errors
func wait(seconds: float):
	var timer = Timer.new()
	timer.one_shot = true
	add_child(timer)
	timer.start(seconds)
	await timer.timeout
	timer.queue_free()

func create_slime(column: int, row: int):
	var new_slime = slime_prefab.instantiate()
	new_slime.position = cell_positions(column, row) 
	new_slime.slime_colour = randi_range(0, new_slime.slime_colours.size() - 1)
	slimes_parent_node.add_child(new_slime)
	new_slime.get_node("Slime Button").connect("pressed", on_slime_clicked)
	new_slime.connect("move_slime_finished", on_slime_moved)
	new_slime.connect("stopped_glowing", on_slime_stopped_glowing)
	new_slime.glow_time = level_settings.glow_time
	new_slime.move_time = base_move_time / speed_multiplier
	slimes.append(new_slime)
	return new_slime

func spawn_slimes():
	for column in range(level_settings.grid_columns):
		#adds an empty array to the end of the grid
		grid.append([])
		for row in range(level_settings.grid_rows):
			if is_cell_gap(column, row):
				grid[column].append(null)
			else:
				grid[column].append(create_slime(column, row))
		
	pick_melting_slimes()
		
	#keep generating until there are no instant matches at the start
	#and that there is already a possible 1-swap matchm
	var valid_starting_grid = false
	while not valid_starting_grid:
		var colours  = get_colours_of_grid()
		if grid_has_match(colours):
			regenerate_starting_grid()
			continue
		#1 instead of 4 so the player starts faster with a possible 1-swap match
		var possible_match = await grid_has_possible_match(colours, 1)
		if possible_match:
			valid_starting_grid = true
		else:
			regenerate_starting_grid()

func regenerate_starting_grid():
	for column in grid.size():
		for row in grid[column].size():
			var slime = grid[column][row]
			if slime != null:
				var new_colour = randi_range(0, slime.slime_colours.size() - 1)
				slime.set_colours_same(new_colour)

func cell_positions(column: int, row: int) -> Vector2:
	#e.g. first slime is 160 + 0 * 64, 368 + 0 *64 for (160, 368)
	return Vector2(start_spawn_x + column * cell_size, start_spawn_y + row * cell_size)

func on_slime_moved():
	GlobalAudio.play_sfx(slime_sliding_sfx)
	rebuild_grid()
	await after_board_change()

func rebuild_grid():
	for column in grid.size():
		for row in grid[column].size():
			#resets every slime's position
			grid[column][row] = null
	for slime in slimes:
		#e.g. (224 - 160) / 64 = 1. so slime is in the column of index 1
		var column = roundi((slime.position.x - start_spawn_x) / cell_size)
		var row = roundi((slime.position.y - start_spawn_y) / cell_size)
		#ensures its within the bounds of the grid
		if (column >= 0 and column < grid.size()) and (row >= 0 and row < grid[column].size()):
			grid[column][row] = slime


func is_cell_gap(column: int, row: int) -> bool:
	return grid_gaps.has(Vector2i(column, row))

func find_grid_gaps():
	grid_gaps.clear()
	#one 64px cell has 16 tiles, 4 per line
	var tiles_per_line = roundi(cell_size / tile_map_layer.tile_set.tile_size.x)
	
	for column in range(level_settings.grid_columns):
		for row in range(level_settings.grid_rows):
			#go to the corner of the 64px cell instead of the centre
			var corner = cell_positions(column, row) - (Vector2(cell_size, cell_size) / 2)
			
			#ensure its inside the tile and not on the edge
			#converts the world coords into coords local to the tile map
			#converts the local coords into tile coords like (1, 10 
			var first_tile = tile_map_layer.local_to_map(tile_map_layer.to_local(corner + Vector2(1, 1)))
			
			for x in tiles_per_line:
				for y in tiles_per_line:
					#gets coords from tileset for each tile in the line by increasing by Vector2i(x, y)
					var atlas_coords  = tile_map_layer.get_cell_atlas_coords(first_tile + Vector2i(x, y))
					if atlas_coords in tiles_data.values():
						grid_gaps[Vector2i(column, row)] = true


func on_slime_clicked():
	if resolving_slimes or level_paused or level_ended:
		return
	
	var clicked_button = get_viewport().gui_get_focus_owner()
	#need to get the parent to be able to call on_slime_selected() as the script is on the parent node
	var clicked_slime = clicked_button.get_parent()
	
	#checks if slime clicked on is glowing
	if clicked_slime.is_glowing:
		#if there's already a slime being controlled
		if controlled_slime != null:
			#unselect that slime
			controlled_slime.unselect_slime() 
		#the new glowing slime clicked on is now controlled
		controlled_slime = clicked_slime 
		controlled_slime.on_slime_selected()

func pick_glowing_slimes(only_when_none_glowing: bool = false):
	#wait for the board to go back to normal then glow to reduce waiting time
	while resolving_slimes:
		await wait(0.01)
	if level_paused or level_ended:
		return
	#only_when_none_glowing is set to true at places where glows would have stopped
	if only_when_none_glowing and slimes.any(func(slime): return slime.is_glowing):
		return
	#filters out the already glowing slimes
	var not_glowing_slimes = slimes.filter(func(slime): return not slime.is_glowing and not slime.is_locked and not slime.is_melting)
	#will only pick slimes that arent already glowing
	if not_glowing_slimes.is_empty():
		return
	not_glowing_slimes.pick_random().slime_glowing()

func glowing_slime_cycle():
	#gets called in ready and runs during the level to continually pick new glowing slimes
	while time_left > 2.5:
		await wait(level_settings.pick_glow_interval)
		#no regular glow cycle during time_stop
		if time_stopped:
			continue
		await pick_glowing_slimes()

func on_slime_stopped_glowing(slime):
	#takes control away from the glowing slime if it was being controlled
	if slime == controlled_slime:
		controlled_slime.unselect_slime()
		controlled_slime = null
	#in time_stop, pick a new slime to glow immediately after the old glow expires
	if time_stopped and not slime.is_locked:
		pick_glowing_slimes(true)


#melting slimes code
#if specific slimes are marked to melt, then the first loop if not ->
#shuffle to randomise then set the first however many slimes needed as melting
func pick_melting_slimes():
	for cell in level_settings.melting_slimes:
		var slime = slime_at(cell)
		if slime != null:
			slime.set_melting_slime(true)
	
	if level_settings.melting_slimes.is_empty():
		var possible_slimes = slimes.duplicate()
		possible_slimes.shuffle()
		for i in (level_settings.number_of_melting_slimes - level_settings.number_of_melting_slimes_spawning):
			possible_slimes[i].set_melting_slime(true)

func reform_melting_slimes(matched_slimes: Array) -> bool:
	var reformed = false
	for slime in matched_slimes:
		#possible to be counted in a match due to powrups
		if slime.is_melting:
			reformed = true
		var cell = cell_of(slime)
		for direction in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var neighbouring_slime = slime_at(cell + direction)
			if neighbouring_slime != null and neighbouring_slime.is_melting:
				neighbouring_slime.set_melting_slime(false)
				reformed = true
	return reformed

func melting_slimes_left() -> int:
	return (slimes.filter(func(s): return s.is_melting)).size()

func spread_melting_slimes():
	var melting_slimes = slimes.filter(func(s): return s.is_melting)
	for slime in melting_slimes:
		var options_to_spread = []
		for direction in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var neighbouring_slime = slime_at(cell_of(slime) + direction)
			if neighbouring_slime != null and not neighbouring_slime.is_melting:
				options_to_spread.append(neighbouring_slime)
		if not options_to_spread.is_empty():
			var chosen_to_spread = options_to_spread.pick_random()
			chosen_to_spread.set_melting_slime(true)
			if chosen_to_spread.is_glowing:
				chosen_to_spread.slime_stop_glowing()

#to fix melting slimes being counted as matchable when checking to shuffle
#healthy slimes temp set to the same colour, checks if theres any lines of 3
func can_ever_match(region: Array) -> bool:
	var same_colours: Array = []
	same_colours.resize(region.size())
	same_colours.fill(0)
	return grid_has_match(get_colours_of_a_region(region, same_colours))

func fix_blocked_region(region: Array, regions: Array) -> bool:
	var changed = false
	while not can_ever_match(region):
		var melting_slimes = region.map(slime_at).filter(func(s): return s != null and s.is_melting)
		if melting_slimes.is_empty():
			break
		
		#test which melting slime to reform
		var reformed = melting_slimes.pick_random()
		for slime in melting_slimes:
			slime.is_melting = false
			var fixes = can_ever_match(region)
			slime.is_melting = true
			if fixes:
				reformed = slime
				break
		
		reformed.set_melting_slime(false)
		move_melting_slimes_elsewhere(reformed, region, regions)
		changed = true
	return changed

func move_melting_slimes_elsewhere(reformed, stuck_region: Array, regions: Array):
	var possible_slimes = slimes.filter(func(s): return s != reformed and not s.is_melting and not s.is_locked and (regions.size() == 1 or not stuck_region.has(cell_of(s))))
	possible_slimes.shuffle()
	
	for slime in possible_slimes:
		var home = regions.filter(func(r): return r.has(cell_of(slime)))[0]
		slime.is_melting = true
		var safe = can_ever_match(home)
		slime.is_melting = false
		if safe:
			slime.set_melting_slime(true)
			if slime.is_glowing:
				slime.slime_stop_glowing()
			return


func find_matches() -> Array:
	var matched_slimes_groups: Array = []
	
	#checks the slimes in every column
	for column in grid.size():
		var colours_adjacent: Array = []
		for row in grid[column].size():
			#check each slime in the column to see if they r viable to become a match
			colours_adjacent = scan_slimes(grid[column][row], colours_adjacent, matched_slimes_groups)
		#calls the function to check if any matches in the column have been made
		save_colours_adjacent(colours_adjacent, matched_slimes_groups)
	
	#checks the slimes in every row
	for row in grid[0].size():
		var colours_adjacent: Array = []
		for column in grid.size():
			colours_adjacent = scan_slimes(grid[column][row], colours_adjacent, matched_slimes_groups)
		#calls the function to check if any matches in the row have been made
		save_colours_adjacent(colours_adjacent, matched_slimes_groups)
	
	return matched_slimes_groups

func scan_slimes(slime, colours_adjacent: Array, matched_slimes_groups: Array) -> Array:
	if slime == null or slime.is_melting:
		save_colours_adjacent(colours_adjacent, matched_slimes_groups)
		return []
	
	#checks if theres nothing or if the colours match
	if colours_adjacent.is_empty() or slime.slime_colour == colours_adjacent[0].slime_colour:
		colours_adjacent.append(slime)
		return colours_adjacent
	
	#calls the function to check if any matches have been made since the colour has changed
	save_colours_adjacent(colours_adjacent, matched_slimes_groups)
	#starts a new array with the current slime after colour changed
	return [slime]

func save_colours_adjacent(colours_adjacent: Array, matched_slimes_groups: Array):
	if colours_adjacent.size() < 3:
		return
	
	#an array to merge two matches if they share a slime
	#duplicate() so it doesnt mess up the actual array
	var merged_slime_group: Array = colours_adjacent.duplicate()
	
	for group in matched_slimes_groups.duplicate():
		var shares_a_slime = false
		for slime in group:
			if colours_adjacent.has(slime):
				shares_a_slime = true
				break
		
		if shares_a_slime:
			#merges the slimes from previous match (except dupes) with current match
			for slime in group:
				if not merged_slime_group.has(slime):
					merged_slime_group.append(slime)
			#remove the previous match so it doesnt count twice for the matches
			matched_slimes_groups.erase(group)
	
	matched_slimes_groups.append(merged_slime_group)


func update_colour_goals_ui():
	for colour in colour_match_labels:
		colour_match_labels[colour].text = str(maxi(0, colour_goals[colour] - colour_matches_made[colour]))

func colour_goals_met() -> bool:
	for colour in colour_goals:
		if colour_matches_made[colour] < colour_goals[colour]:
			return false
	return true

func resolve_matches(award_powerups: bool = true):
	if resolving_slimes:
		return
	resolving_slimes = true
	if controlled_slime != null:
		#pause keyboard input while removing slimes
		controlled_slime.unselect_slime()
	
	var matched_slimes_groups = find_matches()
	while not matched_slimes_groups.is_empty():
		#adds a point for each unique match
		general_matches_made += matched_slimes_groups.size()
		for group in matched_slimes_groups:
			colour_matches_made[group[0].slime_colour] += 1
		update_colour_goals_ui()
		
		var matched_slimes: Array = []
		for group in matched_slimes_groups:
			#makes sure each slime is appended individually and not in a lump group
			matched_slimes.append_array(group)
		
		var earned_powerups: Array = []
		if award_powerups:
			for group in matched_slimes_groups:
				var group_powerups = get_match_powerups(group)
				for powerup in group_powerups:
					powerup["colour"] = group[0].slime_colour
				earned_powerups.append_array(group_powerups)
			apply_powerups(earned_powerups, matched_slimes)
		
		#moved here as some powerups/effects provide bonus matches
		update_highscore_label()
		play_match_sound(earned_powerups)
		if melting_slimes_left() == 0 and melting_slimes_waiting_to_spawn > 0:
				matches_since_all_reformed += matched_slimes_groups.size()
		if reform_melting_slimes(matched_slimes):
			matches_without_reform = 0
		elif melting_slimes_left() > 0:
			matches_without_reform += matched_slimes_groups.size()
		
		await fade_out_slimes(matched_slimes)
		drop_slimes()
		await wait(drop_time)
		respawn_slimes()
		await wait(fade_time)
		matched_slimes_groups = find_matches()
	
	var limit = level_settings.nonreform_matches_before_spreading
	if limit > 0 and matches_without_reform >= limit:
		spread_melting_slimes()
		matches_without_reform = 0
	
	#give control back since the grid is done changing
	if controlled_slime != null:
		controlled_slime.on_slime_selected()
	resolving_slimes = false

func add_extra_matches(amount: int, colour: int):
	general_matches_made += amount
	colour_matches_made[colour] += amount
	update_colour_goals_ui()

func update_highscore_label():
	var extra_matches = general_matches_made - level_settings.general_matches
	#compare whether old highscore or current extra matches is higher
	var highscore = maxi(LevelHighscores.get_highscores(level), extra_matches)
	$"../CanvasLayer/Highscore".text = "Extra Matches Highscore: " + str(highscore)

func fade_out_slimes(matched_slimes: Array):
	for slime in matched_slimes:
		var fade_tween = create_tween()
		#fade the slimes out into transparency
		fade_tween.tween_property(slime, "modulate:a", 0.0, fade_time)
	#wait for the fade to finish then remove the slimes
	await wait(fade_time)
	for slime in matched_slimes:
		remove_slimes(slime)

func remove_slimes(slime):
	for column in grid.size():
		#finds slime's index (row) in the column
		var row = grid[column].find(slime)
		if row != -1:
			#make the position empty after removing slime
			grid[column][row] = null
	
	slimes.erase(slime)
	if slime == controlled_slime:
		controlled_slime = null
	slime.queue_free()


func drop_slimes():
	for column in grid.size():
		#start from the bottom-most row
		var lowest_row = grid[column].size() - 1
		#from bottom-most row, goes up a row each time, stops before index -1 which doesnt exist
		for row in range((grid[column].size() - 1), -1, -1):
			var slime = grid[column][row]
			if is_cell_gap(column, row):
				lowest_row = row - 1
				continue
			if slime == null:
				continue
			if row != lowest_row:
				#update the slime's new position after dropping
				grid[column][lowest_row] = slime
				#its previous position is now empty
				grid[column][row] = null
				slime.move_animation(cell_positions(column, lowest_row))
			#goes to the next row one above
			lowest_row -= 1

func respawn_slimes():
	var spawn_melting_slimes = (melting_slimes_left() == 0 and melting_slimes_waiting_to_spawn > 0 and matches_since_all_reformed >= level_settings.matches_before_melting_slimes_spawn)
	var new_slimes = []
	
	for column in grid.size():
		for row in grid[column].size():
			#checks if the position is empty and not a gap
			if grid[column][row] == null and !is_cell_gap(column, row):
				#then creates a new slime for that position
				var new_slime = create_slime(column, row)
				grid[column][row] = new_slime
				new_slimes.append(new_slime)
				new_slime.modulate.a = 0.0
				create_tween().tween_property(new_slime, "modulate:a", 1.0, fade_time)
	
	if spawn_melting_slimes:
		new_slimes.shuffle()
		var possible_melting_slimes = mini(melting_slimes_waiting_to_spawn, new_slimes.size())
		for i in possible_melting_slimes:
			new_slimes[i].set_melting_slime(true)
			melting_slimes_waiting_to_spawn -= 1
		matches_since_all_reformed = 0


#Grid shuffle code
#get the colours of all the slimes in the grid
func get_colours_of_grid(new_colours: Array = []) -> Array:
	var colours: Array = []
	var i = 0
	for column in grid.size():
		colours.append([])
		for row in grid[column].size():
			var slime = grid[column][row]
			#check for grid gaps
			if slime == null or slime.is_melting:
				colours[column].append(null)
			elif new_colours.is_empty():
				colours[column].append(slime.slime_colour)
			else:
				colours[column].append(new_colours[i])
				i += 1
	return colours

#true if the slime is in any straight line match
func is_in_match(colours: Array, column: int, row: int) -> bool:
	var colour = colours[column][row]
	if colour == null:
		return false
	
	#check for a match with the slimes to the right and left of each slime
	var count = 1
	var c = column - 1
	while c >= 0 and colours[c][row] == colour:
		count += 1
		c -= 1
	c = column + 1
	while c < colours.size() and colours[c][row] == colour:
		count += 1
		c += 1
	if count >= 3:
		return true
	
	#check for a match with the slimes above and below each slime
	count = 1
	var r = row - 1
	while r >= 0 and colours[column][r] == colour:
		count += 1
		r -= 1
	r = row + 1
	while r < colours[column].size() and colours[column][r] == colour:
		count += 1
		r += 1
	return count >= 3

#true if any slime is already in a match
func grid_has_match(colours: Array) -> bool:
	for column in colours.size():
		for row in colours[column].size():
			if is_in_match(colours, column, row):
				return true
	return false

#goes through swapping slimes with each other
#to check for possible matches without moving anything in the grid
func swap_colours(colours: Array, c1: int, r1: int, c2: int, r2: int):
	var temp = colours[c1][r1]
	colours[c1][r1] = colours[c2][r2]
	colours[c2][r2] = temp

#do a Breadth First Search to check for possible matches
func grid_has_possible_match(colours: Array, max_swaps: int = 3) -> bool:
	var queue: Array = []
	var visited: Dictionary = {}
	
	queue.append({
		"colours": colours.duplicate(true),
		"depth": 0
	})
	visited[JSON.stringify(colours)] = true
	
	var queue_index = 0
	while queue_index < queue.size():
		#give time to update the UI to "Checking"
		if queue_index % 100 == 0:
			await wait(0.01)
		var current = queue[queue_index]
		queue_index += 1
		var current_colours  = current["colours"]
		var depth = current["depth"]
		if depth >= max_swaps:
			continue
	
		for column in current_colours.size():
			for row in current_colours[column].size():
				if current_colours[column][row] == null:
					continue
				
				#try swaps with the right and bottom neighbours
				for offset in [Vector2i.RIGHT, Vector2i.DOWN]:
					var c2 = column + offset.x
					var r2 = row + offset.y
					if c2 >= current_colours.size():
						continue
					if r2 >= current_colours[c2].size():
						continue
					if current_colours[c2][r2] == null:
						continue
					
					var new_colours = current_colours.duplicate(true)
					swap_colours(new_colours, column, row, c2, r2)
					#check if the swaps make a match
					if grid_has_match(new_colours):
						return true
					var state_key = JSON.stringify(new_colours)
					#Don't examine what has already been visited
					if visited.has(state_key):
						continue
					visited[state_key] = true
					queue.append({
						"colours": new_colours,
						"depth": depth + 1
					})
	return false

func display_checking_text_after_delay():
	await wait(display_checking_delay)
	if checking_grid:
		display_checking_text = true


#for levels with disconnected grid
func find_disconnected_regions() -> Array:
	var disconnected_regions = []
	var cells_in_regions = {}
	
	for column in grid.size():
		for row in grid[column].size():
			var cell_to_check = Vector2i(column, row)
			if cells_in_regions.has(cell_to_check) or is_cell_gap(column, row):
				continue
			
			#since valid, use the cell as the start of a new region
			var cells_in_a_region = [cell_to_check]
			cells_in_regions[cell_to_check] = true
			var i = 0
			while i < cells_in_a_region.size():
				var cell = cells_in_a_region[i]
				for direction in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
					var neighbouring_cell = cell + direction
					#outside of the grid
					if (neighbouring_cell.x < 0 or neighbouring_cell.x >= grid.size()) or (neighbouring_cell.y < 0 or neighbouring_cell.y >= grid[0].size()):
						continue
					#already in a region or is just a gap
					if cells_in_regions.has(neighbouring_cell) or is_cell_gap(neighbouring_cell.x, neighbouring_cell.y):
						continue
					cells_in_regions[neighbouring_cell] = true
					cells_in_a_region.append(neighbouring_cell)
				i += 1
			
			disconnected_regions.append(cells_in_a_region)
	return disconnected_regions

func get_colours_of_a_region(region: Array, new_colours: Array = []) -> Array:
	var colours = []
	
	#build a blank grid
	for column in grid.size():
		var line = []
		#resize the array to the larger size which initialises new elements with null
		line.resize(grid[column].size())
		colours.append(line)
	
	#get the colours of slimes in the region
	for i in region.size():
		var cell = region[i]
		var slime = slime_at(cell)
		if slime != null and not slime.is_melting:
			if not new_colours.is_empty():
				#test colours to find a good arrangement to shuffle to
				colours[cell.x][cell.y] = new_colours[i]
			else:
				#the current colours in the region
				colours[cell.x][cell.y] = slime.slime_colour
	
	return colours

#shuffles when no more matches are possible (only in the immediate swap range rn tho unfortunately)
func shuffle_if_stuck():
	if time_stopped or resolving_slimes or level_paused or level_ended:
		return
	
	var regions = find_disconnected_regions()
	var fully_connected_board = regions.size() == 1
	var repaired = []
	for region in regions:
		if fix_blocked_region(region, regions):
			repaired.append(region)
	
	for region in regions:
		if fully_connected_board:
			checking_grid = true
			display_checking_text = false
			display_checking_text_after_delay()
		var possible_matches = await grid_has_possible_match(get_colours_of_a_region(region), 3)
		checking_grid = false
		display_checking_text = false
		if region in repaired or not possible_matches:
			await shuffle_region(region, fully_connected_board)

func shuffle_region(region: Array, fully_connected_board: bool):
	while resolving_slimes:
		await wait(0.01)
	#turn each cell into its slime
	var targets: Array = region.map(slime_at)
	if time_stopped or level_paused or level_ended or targets.has(null):
		return
	if targets.any(func(s): return s.is_moving or s.is_locked):
		return
	
	if fully_connected_board:
		resolving_slimes = true
		shuffling_grid = true
	
	if controlled_slime in targets:
		controlled_slime.unselect_slime()
		controlled_slime = null
	for slime in targets:
		slime.is_locked = true
		if slime.is_glowing:
			slime.slime_stop_glowing()
	
	var colour_list = targets.map(func(s): return s.slime_colour)
	var found_new_good_arrangement = false
	for attempt in 500:
		colour_list = colour_list.map(func(c): return randi_range(0, 4))
		var colours = get_colours_of_a_region(region, colour_list)
		#dont want an instant match
		if grid_has_match(colours):
			continue
		#successful if theres possible moves
		if await grid_has_possible_match(colours, 3):
			found_new_good_arrangement = true
			break
	
	if found_new_good_arrangement:
		for slime in targets:
			create_tween().tween_property(slime, "modulate:a", 0.0, fade_time)
		await wait(fade_time)
		for i in targets.size():
			targets[i].set_colours_same(colour_list[i])
			create_tween().tween_property(targets[i], "modulate:a", 1.0, fade_time)
		await wait(fade_time)
	
	for slime in targets:
		slime.is_locked = false
	if fully_connected_board:
		resolving_slimes = false
		shuffling_grid = false
	pick_glowing_slimes(true)


#Power-ups code
#gets the column and row of the slime
func cell_of(slime) -> Vector2i:
	return Vector2i(
		roundi((slime.position.x - start_spawn_x) / cell_size),
		roundi((slime.position.y - start_spawn_y) / cell_size))

#gets the slime in a specific cell
func slime_at(cell: Vector2i):
	if (cell.x < 0 or cell.x >= grid.size()) or (cell.y < 0 or cell.y >= grid[0].size()):
		return null
	return grid[cell.x][cell.y]

#Power-up: matches of >3 in a line
func get_matches(cells: Dictionary) -> Array:
	var matches: Array = []
	for cell in cells:
		#(horizontal) start at the first slime in the match from left
		if not cells.has(cell + Vector2i.LEFT):
			var matched_cells: Array = [cell]
			#while there are still more slimes to the right
			while cells.has(matched_cells.back() + Vector2i.RIGHT):
				matched_cells.append(matched_cells.back() + Vector2i.RIGHT)
			if matched_cells.size() >= 3:
				matches.append({"cells": matched_cells, "horizontal": true})
			
		#(vertical) start at the first slime in the match from top
		if not cells.has(cell + Vector2i.UP):
			var matched_cells: Array = [cell]
			#while there are still more slimes to the bottom
			while cells.has(matched_cells.back() + Vector2i.DOWN):
				matched_cells.append(matched_cells.back() + Vector2i.DOWN)
			if matched_cells.size() >= 3:
				matches.append({"cells": matched_cells, "horizontal": false})
	return matches

#check if the slime is at one of the ends or centre or neither
func position_in_match(matched_cells: Array, cell: Vector2i) -> String:
	var index = matched_cells.find(cell)
	if index == 0 or index == matched_cells.size() - 1:
		return "end"
	if abs(index * 2 - (matched_cells.size() - 1)) <= 1:
		return "centre"
	return "other"

func get_powerups(cells: Dictionary) -> Array:
	var matches = get_matches(cells)
	var earned_powerups: Array = []
	
	#powerups for straight line matches of 4 and 5
	for a_match in matches:
		if a_match.cells.size() == 4:
			earned_powerups.append({"type": "sameification", "match": a_match})
		if a_match.cells.size() >= 5:
			earned_powerups.append({"type": "clear_lines", "match": a_match})
	
	#checking the shapes of matches to assign powerups
	for h in matches:
		if not h.horizontal:
			continue
		for v in matches:
			if v.horizontal:
				continue
			for cell in h.cells:
				#if no overlapping matches and the match is just in one direction
				if not v.cells.has(cell):
					continue
				var h_pos = position_in_match(h.cells, cell)
				var v_pos = position_in_match(v.cells, cell)
				
				if h_pos == "centre" and v_pos == "centre":
					#small cross: match of 3 through each direction
					if h.cells.size() > 3 and v.cells.size() > 3:
						#big cross: both arms of the cross more than 3 in a row
						earned_powerups.append({"type": "big_cross", "centre": cell})
					else:
						earned_powerups.append({"type": "small_cross", "centre": cell})
				#'T' match: the second match's end overlapping at centre of the first
				elif (h_pos == "centre" and v_pos == "end") or (h_pos == "end" and v_pos == "centre"):
					earned_powerups.append({"type": "time_stop"})
				#arrow tip match: both matches overlap at their ends
				elif h_pos == "end" and v_pos == "end":
					earned_powerups.append({"type": "slip_n_slide"})
	
	#big cross clears entire grid so stop it from earning bonus matches the lines of 5+ get
	if earned_powerups.any(func(e): return e["type"] == "big_cross"):
		#give only the effects of big_cross and no clear_lines
		earned_powerups = earned_powerups.filter(func(e): return e["type"] != "clear_lines")
	
	return earned_powerups

func get_match_powerups(matched_cells: Array) -> Array:
	var cells: Dictionary = {}
	for slime in matched_cells:
		cells[cell_of(slime)] = true
	return get_powerups(cells)

#checks which and then adds uses to the powerup earned 
func apply_powerups(earned_powerups: Array, matched_slimes: Array):
	for powerup in earned_powerups:
		match powerup["type"]:
			"sameification", "time_stop", "slip_n_slide":
				powerups[powerup["type"]] += 1
			"clear_lines":
				add_extra_matches(1, powerup["colour"])
				add_cells_to_clear(clear_lines(powerup["match"]), matched_slimes)
			"small_cross":
				add_extra_matches(2, powerup["colour"])
				add_cells_to_clear(clear_crosses(powerup["centre"], 2), matched_slimes)
			"big_cross":
				var general_matches_to_add = (maxi(level_settings.grid_columns, level_settings.grid_rows) - 1)
				add_extra_matches(general_matches_to_add, powerup["colour"])
				add_cells_to_clear(get_all_cells(), matched_slimes)
	update_powerups_ui()

#adds slimes that were part of special matches to be cleared
func add_cells_to_clear(cells: Array, matched_slimes: Array):
	for cell in cells:
		var slime = slime_at(cell)
		if slime != null and not matched_slimes.has(slime):
			matched_slimes.append(slime)

func get_all_cells():
	var cells: Array = []
	for column in grid.size():
		for row in grid[column].size():
			cells.append(Vector2i(column, row))
	return cells


#sameification powerup
func use_sameification():
	if powerups["sameification"] <= 0 or controlled_slime == null or resolving_slimes or playing_animation or level_paused or level_ended:
		return
	
	var cell = cell_of(controlled_slime)
	#try left and right, then above and below
	for pair in [[Vector2i.LEFT, Vector2i.RIGHT], [Vector2i.UP, Vector2i.DOWN]]:
		var a_slime = slime_at(cell + pair[0])
		var b_slime = slime_at(cell + pair[1])
		if (a_slime != null and b_slime != null) and (not a_slime.is_locked and not b_slime.is_locked) and (not a_slime.is_melting and not b_slime.is_melting):
			var colour = controlled_slime.slime_colour
			playing_animation = true
			GlobalAudio.play_sfx(slime_match_sfx)
			GlobalAudio.play_sfx(slime_match_sfx)
			await powerup_animation.play_powerup_animation(sameification_texture)
			playing_animation = false
			a_slime.set_colours_same(colour)
			b_slime.set_colours_same(colour)
			powerups["sameification"] -= 1
			update_powerups_ui()
			await after_board_change()
			return

#time stop powerup
func use_time_stop():
	if powerups["time_stop"] <= 0 or time_stopped or resolving_slimes or playing_animation or level_paused or level_ended:
		return
	
	playing_animation = true
	GlobalAudio.play_sfx(ice_clink_sfx)
	await powerup_animation.play_powerup_animation(time_stop_texture)
	playing_animation = false
	powerups["time_stop"] -= 1
	update_powerups_ui()
	time_stopped = true
	time_stop_left = 10.0
	pick_glowing_slimes(true)
	$"../CanvasLayer/Power-ups/Time Stop/Time Stop Panel".visible = true

func after_board_change():
	if time_stopped:
		handle_time_stopped_moves()
	else:
		await resolve_matches()
		await shuffle_if_stuck()

#matches dont resolve yet in time stop, resolve all at once when it ends
func handle_time_stopped_moves():
	var newly_matched = 0
	for group in find_matches():
		for slime in group:
			if not slime.is_locked:
				lock_slime(slime)
				newly_matched += 1
	if newly_matched > 0:
		pick_glowing_slimes(true)

#so slimes locked into matches will not glow
func lock_slime(slime):
	slime.is_locked = true
	slime.modulate = Color(0.6, 0.6, 0.6)
	if slime.is_glowing:
		slime.slime_stop_glowing()

func end_time_stop():
	time_stopped = false
	for slime in slimes:
		slime.is_locked = false
		slime.modulate = Color.WHITE
	$"../CanvasLayer/Power-ups/Time Stop/Time Stop Panel".visible = false
	await resolve_matches()
	await shuffle_if_stuck()

#slip n' slide powerup
func use_slip_n_slide():
	if powerups["slip_n_slide"] <= 0 or slip_n_slide or playing_animation or level_paused or level_ended:
		return
	
	playing_animation = true
	GlobalAudio.play_sfx(fast_whoosh_sfx)
	await powerup_animation.play_powerup_animation(slip_n_slide_texture)
	playing_animation = false
	powerups["slip_n_slide"] -= 1
	update_powerups_ui()
	slip_n_slide = true
	set_speed(1.5)
	await wait(15.0)
	set_speed(1.0)
	slip_n_slide = false

func set_speed(multiplier: float):
	speed_multiplier = multiplier
	fade_time = base_fade_time / multiplier
	drop_time = base_drop_time / multiplier
	for slime in slimes:
		slime.move_time = base_move_time / multiplier

#lines of 5+ line clear effect
func clear_lines(a_match: Dictionary) -> Array:
	var matched_cells: Array = a_match["cells"]
	var size = matched_cells.size()
	
	var centre_index = (size - 1) / 2
	#pick one at random if the line match is of an even no. of slimes
	if size % 2 == 0 and randi() % 2 == 0:
		centre_index += 1
	var centre: Vector2i = matched_cells[centre_index]
	
	var cells: Array = []
	for column in grid.size():
		cells.append(Vector2i(column, centre.y))
	for row in grid[0].size():
		cells.append(Vector2i(centre.x, row))
	return cells

#cross matches clear effect
func clear_crosses(centre: Vector2i, radius: int) -> Array:
	var cells: Array = []
	for x in range(-radius, radius + 1):
		for y in range(-radius, radius + 1):
			cells.append(centre + Vector2i(x, y))
	return cells

func pause(is_paused: bool):
	level_paused = is_paused
	if level_paused:
		$"../CanvasLayer/Time Left label".visible = false
		$"../CanvasLayer/Time Left Value".visible = false
		$"../CanvasLayer/Objective Label".visible = false
		$"../CanvasLayer/Highscore". visible = false
		$"../CanvasLayer/Power-ups/Sameification".visible = false
		$"../CanvasLayer/Power-ups/Time Stop".visible = false
		$"../CanvasLayer/Power-ups/Slip N' Slide".visible = false
	else:
		$"../CanvasLayer/Time Left label".visible = true
		$"../CanvasLayer/Time Left Value".visible = true
		$"../CanvasLayer/Objective Label".visible = true
		$"../CanvasLayer/Highscore". visible = true
		$"../CanvasLayer/Power-ups/Sameification".visible = true
		$"../CanvasLayer/Power-ups/Time Stop".visible = true
		$"../CanvasLayer/Power-ups/Slip N' Slide".visible = true


#sfx
func play_repeated(sound, times: int, gap: float):
	for i in times:
		GlobalAudio.play_sfx(sound)
		await wait(gap)

func play_match_sound(earned_powerups: Array):
	var types = earned_powerups.map(func(p): return p["type"])
	
	if "big_cross" in types:
		play_repeated(slime_match_sfx, 10, 0.05)
	elif "small_cross" in types:
		play_repeated(slime_match_sfx, 5, 0.1)
	elif "clear_lines" in types:
		play_repeated(slime_match_sfx, 3, 0.1)
	elif "slip_n_slide" in types:
		GlobalAudio.play_sfx(fast_whoosh_sfx)
	elif "time_stop" in types:
		GlobalAudio.play_sfx(ice_clink_sfx)
	elif "sameification" in types:
		play_repeated(slime_match_sfx, 2, 0.1)
	else:
		GlobalAudio.play_sfx(slime_match_sfx)


func win_or_lose():
	if time_left <= 0:
		$"../CanvasLayer/Time Left label".visible = false
		$"../CanvasLayer/Time Left Value".visible = false
		$"../CanvasLayer/Objective Label".visible = false
		$"../CanvasLayer/Highscore". visible = false
		$"../CanvasLayer/Power-ups/Sameification".visible = false
		$"../CanvasLayer/Power-ups/Time Stop".visible = false
		$"../CanvasLayer/Power-ups/Slip N' Slide".visible = false
		pause_screen.escape_button.visible = false
		
		level_ended = true
		if general_matches_made >= level_settings.general_matches and colour_goals_met() and melting_slimes_left() == 0 and melting_slimes_waiting_to_spawn == 0:
			var extra_matches = general_matches_made - level_settings.general_matches
			var new_highscore = LevelHighscores.increase_highscore(level, extra_matches)
			LevelHighscores.completed_levels[level] = true
			LevelHighscores.save_highscores()
			LevelHighscores.unlock_next_level(level.trim_prefix("level_").to_int())
			level_won.emit(level_settings.next_level_path, extra_matches, LevelHighscores.get_highscores(level), new_highscore)
		else:
			level_lost.emit()
