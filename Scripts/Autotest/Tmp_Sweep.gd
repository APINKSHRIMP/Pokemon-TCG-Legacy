extends Node
const TIMES := ["Morning", "Afternoon", "Evening", "Night", "Bedtime"]
const HARB := ["Alexander_House_Downstairs","Alexander_House_Upstairs","Cafe","Card_Mart","Celeste_Harbour","Ellie_House_Downstairs","Ellie_House_Upstairs","Fish_Shop","Fish_Shop_Downstairs","Gym_Challenge_Hall","Gym_Challenge_Reception","Gym_Plaza","Rocket_Mart","TownHall","TownHall_Upstairs","TrainStation","Verdant_Forest","Windmill"]
const SILV := ["Port_Silver","Port_Silver_Card_Mart","Port_Silver_Flats","Port_Silver_Hotel_Room_Olly_Ellie","Port_Silver_Hotel_Room_Alexander","Port_Silver_Hotel_Room","Neo_Tournament_Reception","Neo_Tournament_Hall","Port_Silver_Food_Hall","Port_Silver_Gift_Shop","Port_Silver_Hotel","Port_Silver_Lake","Port_Silver_Restaurant","Port_Silver_Station","Port_Silver_Town_Hall"]
const GOLD := ["Goldridge_Aquarium","Goldridge_Aquarium_Tunnel","Goldridge_Card_Shop","Goldridge_Cliff","Goldridge_Harbour","Goldridge_Inn","Goldridge_Mine","Goldridge_Ridge","Goldridge_Silph_Lobby"]
const ISLE := ["Southern_Island"]
func _ready() -> void:
	GameState.start_new_game(1)
	GameState.apply_new_game_answers(GameState.FAMILIARITY_PLAYED, false)
	var run := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		run[kv[0]] = kv[1] if kv.size() > 1 else ""
	var maps: Array = {"harbour": HARB, "silver": SILV, "gold": GOLD, "isle": ISLE}[run.region]
	for f in str(run.get("flags", "")).split(",", false): GameState.set_flag(f)
	for i in range(1, 9):
		pass
	for kv in str(run.get("set", "")).split(",", false):
		var p := kv.split(":"); GameState.progress[p[0]] = int(p[1]) if p[1].is_valid_int() else p[1]
	var full: bool = run.has("names")
	for day in range(int(run.get("from", "1")), int(run.get("to", "13")) + 1):
		GameState.progress["date"] = day
		for t in TIMES:
			GameState.progress["time"] = t
			var line := "D%d %s:" % [day, t.left(3)]
			var beat := []
			for m in maps:
				var c := CharacterSchedule.cast_for(m, day, t, MapManager.evaluate_condition)
				var fresh := []
				for o in c.opponents:
					if not GameState.has_beaten_opponent(o.name): fresh.append(o.name)
				beat.append_array(fresh)
				if run.has("who"):
					for e in c.npcs + c.opponents:
						for w in str(run.who).split("|"):
							if str(e.name).begins_with(w): print("W%d %s %s: %s @%s | %s | %s" % [day, t.left(3), m.right(10), e.name, str(e.get("position","")), e.get("meet_text",""), e.get("repeat_text","")])
				if c.npcs.size() + c.opponents.size() > 0:
					line += " %s %d/%d/%d" % [m.replace("Port_Silver","PS").replace("Goldridge","G"), c.npcs.size(), c.opponents.size(), fresh.size()]
					if full: line += "[" + ", ".join(c.npcs.map(func(x): return x.name)) + " | " + ", ".join(fresh) + "]"
			print(line)
			if t != "Bedtime" or true:
				for b in beat: GameState.mark_opponent_beaten(b)
	get_tree().quit()
