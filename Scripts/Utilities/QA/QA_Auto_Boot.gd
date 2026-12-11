extends SceneTree

# Boots QA_Auto (see that file).

func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	var scr = load("res://Scripts/Utilities/QA/QA_Auto.gd")
	if scr == null or not scr.can_instantiate():
		printerr("QA AUTO: QA_Auto.gd failed to load")
		quit(1)
		return
	root.add_child(scr.new())
