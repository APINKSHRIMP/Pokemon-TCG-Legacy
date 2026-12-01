class_name PokemonTeleporter
extends OverworldPokemon

## TELEPORTING template (2026-12-01) -- Abra, Kadabra, Alakazam, Ralts, Natu... The timed
## twin of BURYING: every INTERVAL seconds, CHANCE% to blink in at the spawn point with
## Mewtwo's teleport played in reverse (a white line widening out, the white draining
## away -- TeleportFxScript.appear), look about for its up time, then blink out with the same
## vanish Mewtwo uses in the Windmill (TeleportFxScript.vanish).
##
## Up time: the spawn point's `up_time` if set, else the species' `up_time` in the
## registry, else DEFAULT_UP_TIME -- the same keys and editor row as burying.

# ---- tweakables -------------------------------------------------------------
const Z := 1
const TeleportFxScript := preload("res://Scripts/Objects_And_Classes/Teleport_Fx.gd")
const DEFAULT_UP_TIME := 6.0
## Seconds between glances while it is there.
const LOOK_MIN := 1.2
const LOOK_MAX := 2.8
# -----------------------------------------------------------------------------

enum Phase { APPEARING, UP, VANISHING }

var _phase: int = Phase.APPEARING
var _time: float = 0.0
var _up_time: float = DEFAULT_UP_TIME
var _look_timer: float = 0.0


func _template_ready() -> void:
	z_as_relative = false
	z_index = Z
	animating = false
	var point_up := float(spawn_point.get("up_time", 0))
	var species_up := float(species_data.get("up_time", 0))
	_up_time = point_up if point_up > 0.0 else (species_up if species_up > 0.0 else DEFAULT_UP_TIME)
	set_facing("down")
	TeleportFxScript.appear(self).finished.connect(_on_appeared)


func _on_appeared() -> void:
	if _phase != Phase.APPEARING:
		return
	_phase = Phase.UP
	_time = 0.0
	_look_timer = randf_range(LOOK_MIN, LOOK_MAX)


func _template_process(delta: float) -> void:
	if _phase != Phase.UP:
		return
	_time += delta
	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_timer = randf_range(LOOK_MIN, LOOK_MAX)
		set_facing(DIRECTIONS[randi() % DIRECTIONS.size()])
	if _time >= _up_time:
		_phase = Phase.VANISHING
		set_facing("down")
		TeleportFxScript.vanish(self).finished.connect(func() -> void:
			if is_instance_valid(self):
				despawn())
