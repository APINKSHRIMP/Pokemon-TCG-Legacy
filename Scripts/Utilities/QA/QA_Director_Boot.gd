extends SceneTree

# Boots QA_Director (see that file for the command line).

func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	root.add_child(load("res://Scripts/Utilities/QA/QA_Director.gd").new())
