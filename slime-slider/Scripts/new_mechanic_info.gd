extends CanvasLayer

signal closed


func show_info(title: String, info:String):
	$"Panel/New Mechanic".text = title
	$"Panel/Mechanic Info".text = info
	$Panel/Button.pressed.connect(ok_pressed)

func ok_pressed():
	closed.emit()
	queue_free()
