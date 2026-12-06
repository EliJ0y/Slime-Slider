extends CanvasLayer

@onready var powerup: Sprite2D = $"Power-up"
@onready var glow: Sprite2D = $Glow
var tween: Tween

# Called when the node enters the scene tree for the first time.
func play_powerup_animation(texture: Texture2D):
	if tween:
		tween.kill()
	powerup.texture = texture
	powerup.scale = Vector2(0.2, 0.2)
	glow.scale = Vector2(0.5, 0.5)
	glow.modulate = Color(1.0, 0.84, 0.0, 1.0)
	visible = true
	
	#make the tweens run simultaneously
	tween = create_tween().set_parallel(true)
	tween.tween_property(powerup, "scale", Vector2.ONE, 0.75)
	tween.tween_property(glow, "scale", Vector2(40.0, 40.0), 0.75)
	tween.chain().tween_interval(0.25)
	tween.chain().tween_callback(func(): visible = false)
	await tween.finished
