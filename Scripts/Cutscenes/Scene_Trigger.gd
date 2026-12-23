class_name SceneTrigger
extends Node
## A scene waiting at a spot on the map: `go` is called once, the first time the player walks
## within `near` px of it with nothing else going on and `ready_when` (if there is one) saying yes.

var map: Node2D
var spot := Vector2.ZERO
var near := 0.0
var go := Callable()
var ready_when := Callable()


static func wait_at(map_scene: Node2D, marker_name: String, within: float, then: Callable,
		only_when: Callable = Callable()) -> void:
	var mark := map_scene.get_node_or_null(marker_name) as Node2D
	if mark == null:
		push_error("SceneTrigger: %s has no %s" % [map_scene.name, marker_name])
		return
	var trigger := SceneTrigger.new()
	trigger.map = map_scene
	trigger.spot = mark.global_position
	trigger.near = within
	trigger.go = then
	trigger.ready_when = only_when
	map_scene.add_child(trigger)


func _process(_delta: float) -> void:
	var player: Node2D = map.get_node("Player")
	if MapManager.cutscene_active or not player.can_move:
		return
	if player.global_position.distance_to(spot) < near and (ready_when.is_null() or ready_when.call()):
		set_process(false)
		go.call()
		queue_free()
