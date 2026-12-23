class_name PhoneLog
extends RefCounted

## Everything the phone has said to the player: each story call kept as text messages, plus real texts.
## GameState.progress["phone_log"] = [{"who", "text", "day", "time"}], oldest first.

const KEY := "phone_log"
const READ_KEY := "phone_read"      ## who -> how many of their messages have been seen
const MAX_KEPT := 400


static func all() -> Array:
	return GameState.progress.get(KEY, [])


static func from(who: String) -> Array:
	return all().filter(func(m: Dictionary) -> bool: return m.get("who", "") == who)


## Everyone who has ever written, most recent first.
static func senders() -> Array:
	var out: Array = []
	for m: Dictionary in all():
		out.erase(m["who"])
		out.push_front(m["who"])
	return out


static func unread(who: String = "") -> int:
	var seen: Dictionary = GameState.progress.get(READ_KEY, {})
	var total := 0
	for s: String in (senders() if who == "" else [who]):
		total += maxi(0, from(s).size() - int(seen.get(s, 0)))
	return total


static func mark_read(who: String) -> void:
	var seen: Dictionary = GameState.progress.get(READ_KEY, {})
	seen[who] = from(who).size()
	GameState.progress[READ_KEY] = seen
	GameState.save_progress()


## A video call, as the texts that go with it. Expression tags and steps that are not speech are dropped.
static func note_call(config: Dictionary) -> void:
	add(String(config.get("speaker", "")), config.get("lines", []))


static func add(who: String, lines: Array) -> void:
	if who == "" or GameState.test_match_mode:
		return
	var log_list: Array = GameState.progress.get(KEY, [])
	for line in lines:
		if not line is String:
			continue
		var text := strip_tags(line)
		if text != "":
			log_list.append({"who": who, "text": text, "day": GameState.get_date(), "time": GameState.get_time()})
	while log_list.size() > MAX_KEPT:
		log_list.pop_front()
	GameState.progress[KEY] = log_list
	GameState.save_progress()


static func strip_tags(line: String) -> String:
	var text := line.replace("[NAME]", GameState.get_player_name()).replace("[TIME]", GameState.get_time()) \
		.replace("[time]", GameState.get_time().to_lower())
	var tags := RegEx.new()
	tags.compile("\\[[^\\]]*\\]")
	return tags.sub(text, "", true).strip_edges()
