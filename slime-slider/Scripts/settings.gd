extends Control

@onready var master_bus = AudioServer.get_bus_index("Master")
@onready var music_bus = AudioServer.get_bus_index("Music")
@onready var sound_bus = AudioServer.get_bus_index("Sound")
@onready var pause_screen: CanvasLayer = $".."


func set_volume(bus: int, value: float):
	AudioServer.set_bus_volume_db(bus, linear_to_db(value / 10.0))


func _on_master_slider_value_changed(value: float) -> void:
	set_volume(master_bus, value)

func _on_music_slider_value_changed(value: float) -> void:
	set_volume(music_bus, value)

func _on_sound_slider_value_changed(value: float) -> void:
	set_volume(sound_bus, value)

func _on_back_button_pressed() -> void:
	pause_screen.close_settings()
