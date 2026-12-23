extends AudioStreamPlayer2D

var music_player: AudioStreamPlayer

func play_music(stream: AudioStream, volume = 0.0):
	if music_player:
		music_player.stop()
		music_player.queue_free()
	
	music_player = AudioStreamPlayer.new()
	music_player.stream = stream
	music_player.name = "music_player"
	music_player.volume_db = volume
	music_player.bus = "Music"
	add_child(music_player)
	music_player.play()

func restart_music():
	if music_player:
		music_player.stop()
		music_player.play()

func play_sfx(stream: AudioStream, volume = 0.0):
	var sfx_player = AudioStreamPlayer.new()
	sfx_player.stream = stream
	sfx_player.name = "sfx_player"
	sfx_player.volume_db = volume
	sfx_player.bus = "Sound"
	add_child(sfx_player)
	sfx_player.play()
	await sfx_player.finished
	sfx_player.queue_free()
