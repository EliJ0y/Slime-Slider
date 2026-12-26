extends CharacterBody2D

signal move_slime_finished
signal stopped_glowing(slime)

var green_slime = preload("res://Assets/green-slime.png")
var blue_slime = preload("res://Assets/blue-slime.png")
var yellow_slime = preload("res://Assets/yellow-slime.png")
var red_slime = preload("res://Assets/red-slime.png")
var purple_slime = preload("res://Assets/purple-slime.png")

var green_melting_slime = preload("res://Assets/green-melting-slime.png")
var blue_melting_slime = preload("res://Assets/blue-melting-slime.png")
var yellow_melting_slime = preload("res://Assets/yellow-melting-slime.png")
var red_melting_slime = preload("res://Assets/red-melting-slime.png")
var purple_melting_slime = preload("res://Assets/purple-melting-slime.png")

var slime_colours: Array = [green_slime, blue_slime, yellow_slime, red_slime, purple_slime]
var slime_melting_colours: Array = [green_melting_slime, blue_melting_slime, yellow_melting_slime, red_melting_slime, purple_melting_slime]
@export var slime_colour: int

const cell_size = 64
var move_time = 0.2

var is_moving = false
var is_glowing = false
var is_locked = false
var glow_time = 2.0
var glow_timer: Timer #so each slime's glow stops after the correct duration
var is_melting = false

var slime_selected = false
var swipe_total_distance := Vector2.ZERO
var swipe_min_distance = 30.0
var finished_swiping = false

func _ready() -> void:
	$"Slime Sprite".texture = slime_colours[slime_colour]
	set_physics_process(false)
	$"White Border".visible = false
	$"Black Border".visible = false
	
	glow_timer = Timer.new()
	glow_timer.one_shot = true
	add_child(glow_timer)
	glow_timer.timeout.connect(slime_stop_glowing)

func get_input():
	if is_moving:
		return
	var direction = Vector2i.ZERO
	
	#don't allow holding down the keys
	if Input.is_action_just_pressed("up"):
		direction = Vector2i.UP
	elif Input.is_action_just_pressed("down"):
		direction = Vector2i.DOWN
	elif Input.is_action_just_pressed("left"):
		direction = Vector2i.LEFT
	elif Input.is_action_just_pressed("right"):
		direction = Vector2i.RIGHT
	
	if direction != Vector2i.ZERO:
		move_one_tile(direction)

#checks for the direction across the whole swipe to reduce wrong movement
func _input(event) -> void:
	if !slime_selected:
		return
	
	#checks for a new screen touch
	if event is InputEventScreenTouch and event.pressed:
		swipe_total_distance = Vector2.ZERO
		finished_swiping = false
	
	elif event is InputEventScreenDrag and !finished_swiping:
		#adds movement since the last swipe
		swipe_total_distance += event.relative
		if swipe_total_distance.length() >= swipe_min_distance:
			finished_swiping = true
			var direction = Vector2i.ZERO
			#checks if the absolute horizontal movement was more than absolute vertical movement
			if abs(swipe_total_distance.x) > abs(swipe_total_distance.y):
				if swipe_total_distance.x < 0:
					direction = Vector2i.LEFT
				else:
					direction = Vector2i.RIGHT
			else:
				if swipe_total_distance.y < 0:
					direction = Vector2i.UP
				else:
					direction = Vector2i.DOWN
			
			if !is_moving:
				finished_swiping = true
				move_one_tile(direction)

func move_one_tile(direction: Vector2i):
	#dont start another move while any slime is still moving
	for other in get_parent().get_children():
		if other.get("is_moving"):
			return
	
	#e.g. Vector2i.UP is (0, -1) so this will be (0, -64) and only moves in the one direction i want
	var offset = Vector2(direction * cell_size)
	var start_position = global_position
	var collision = KinematicCollision2D.new()
	
	#checks for collisions by taking object's position and how far it will move
	if test_move(global_transform, offset, collision):
		var collided_object = collision.get_collider()
		if collided_object is CharacterBody2D:
			#ignore slimes locked in time stop
			if collided_object.is_locked or collided_object.is_melting:
				return
			#move other slime first so controlled slime's global position hasnt updated yet
			collided_object.move_animation(global_position)
			#then move the controlled slime like normal
			await move_animation(global_position + offset)
			if is_instance_valid(collided_object):
				collided_object.global_position = start_position
			move_slime_finished.emit()
			return
		else:
			return
	#if no collision, move controlled slime like normal
	await move_animation(global_position + offset)
	move_slime_finished.emit()

func move_animation(target_position: Vector2):
	is_moving = true
	var tween = create_tween()
	tween.tween_property(self, "global_position", target_position, move_time)
	await tween.finished
	is_moving = false

func on_slime_selected():
	slime_selected = true
	$"Black Border".visible = true
	swipe_total_distance = Vector2.ZERO
	finished_swiping = false
	set_physics_process(true)

func unselect_slime():
	slime_selected = false
	$"Black Border".visible = false
	set_physics_process(false)

func _physics_process(delta: float) -> void:
	get_input()

func slime_glowing():
	if !is_glowing and !is_locked and !is_melting:
		is_glowing = true
		$"White Border".visible = true
		glow_timer.start(glow_time)

func slime_stop_glowing():
	glow_timer.stop()
	is_glowing = false
	$"White Border".visible = false
	$"Black Border".visible = false
	#sends signal to game_manager.gd when a slime stops glowing
	stopped_glowing.emit(self) 

#to change the colours of neighbouring slimes during sameification
#and also to change to melting sprites if slime is melting
func set_colours_same(new_colour: int):
	slime_colour = new_colour
	var textures
	if is_melting:
		textures = slime_melting_colours
	else:
		textures = slime_colours
	$"Slime Sprite".texture = textures[slime_colour]


func set_melting_slime(melting: bool):
	is_melting = melting
	set_colours_same(slime_colour)
