extends SceneTree

# Boots Gif_Director (see that file for the command line).

func _init() -> void:
	_boot.call_deferred()


func _boot() -> void:
	root.add_child(load("res://Scripts/Utilities/Trailer_Director.gd").new())
