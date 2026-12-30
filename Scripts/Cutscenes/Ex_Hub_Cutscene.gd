class_name ExHubCutscene
extends ExCutscene
## The island in the middle of the EX League: getting there, the queue, the scoreboard, the runway and Scott's chairs.

const GROUP := "EX LEAGUE — THE ISLAND"
const SCENES := {
	"arrive": {"title": "Off the plane — Scott, choose a deck", "map": "EX_Airfield"},
	"hotel": {"title": "The hotel — room 9", "map": "EX_Hotel", "from": "EX_Hub", "after": "arrive", "chain": true},
	"queue_1": {"title": "The queue — nobody knows what it's for", "map": "EX_Hub", "mark": "Queue_End", "times": ["Morning", "Afternoon", "Evening"], "after": "arrive"},
	"queue_2": {"title": "The queue — it moved", "map": "EX_Hub", "mark": "Queue_End", "times": ["Morning", "Afternoon", "Evening"], "after": "queue_1", "wins": 4},
	"queue_3": {"title": "The queue — the chair", "map": "EX_Hub", "mark": "Queue_End", "times": ["Morning", "Afternoon", "Evening"], "after": "queue_2", "wins": 4},
	"scoreboard_1": {"title": "The scoreboard — your name, nearly", "map": "EX_Hub", "mark": "Scoreboard_Mark", "times": ["Morning", "Afternoon", "Evening"], "after": "arrive", "wins": 2},
	"scoreboard_2": {"title": "The scoreboard — up a row", "map": "EX_Hub", "mark": "Scoreboard_Mark", "times": ["Morning", "Afternoon", "Evening"], "after": "scoreboard_1", "flag": "ex_first_mini"},
	"scoreboard_3": {"title": "The scoreboard — the telephone", "map": "EX_Hub", "mark": "Scoreboard_Mark", "times": ["Morning", "Afternoon", "Evening"], "after": "scoreboard_2", "flag": "ex_minis"},
	"runway": {"title": "Evening — you're the end of the runway", "map": "EX_Airfield", "mark": "Lamp_Man", "times": ["Evening"], "after": "arrive", "wins": 4},
	"chairs_1": {"title": "400 chairs", "map": "EX_Hub", "mark": "Welcome", "times": ["Morning", "Afternoon"], "after": "arrive", "flag": "ex_first_mini"},
	"chairs_2": {"title": "400 more chairs", "map": "EX_Hub", "mark": "Welcome", "times": ["Morning", "Afternoon"], "after": "chairs_1", "wins": 4, "flag": "ex_minis"},
}

const SCOTT := "League Founder Scott"
const WILMA := "Pilot Wilma"
const KEITH := "Lamp Man Keith"
const KEEPER := "Scorekeeper Phineas"
const CRESSIDA := "Receptionist Cressida"
const BETTANY := "Queuer Bettany"
const CLEMENT := "Queuer Clement"
const MARJORIE := "Queuer Marjorie"
const DIGORY := "Queuer Digory"
const OTTILIE := "Queuer Ottilie"
const QUEUE := {BETTANY: "Queue_1", CLEMENT: "Queue_2", MARJORIE: "Queue_3", DIGORY: "Queue_4", OTTILIE: "Queue_5"}
const DECK_KEY := "ex_starter_deck"
const DECKS := {"Ruby": ["EX Ruby & Sapphire", "ex1"], "Sapphire": ["EX Ruby & Sapphire", "ex1"]}

const TITLE := "The Pokémon EX League"
const LANDED := [WILMA, "There we are. If anybody asks, that was a landing. Mind the steps. There's one missing. You'll know which one when you get to it."]
const HELLO := [
	[SCOTT, "[!] You CAME! Everybody says that they'll come, and then they look at how far it is."],
	[SCOTT, "I'm Scott. I saw you at the e-Card Championship. Row 14. You stood up when [OTHER] won, and you didn't sit down again. The man behind you wrote me a letter."],
	[SCOTT, "And I thought, that's not somebody who wants to watch. That's somebody who wants a go."],
	[SCOTT, "So here it is! Four areas, four bosses, and a hall with a very big door. And the cards are bigger. Some of these Pokémon count for TWO."],
	[SCOTT, "You haven't got any, have you? No. You've got a kettle. That's alright. Pick a box. It's on the house. The house is also me."],
]
const SURE := "%s? That's the one I'd have picked. I'd have said that about the other one as well. Sure?"
const RULES := [
	[SCOTT, "Now, it's four gates. Desert, camp, space and the old city, and the plaza's in the middle. There's somebody in charge behind each one. They'll go easy on you. I've asked them to."],
	[SCOTT, "Beat all four, and they stop going easy on you. I've asked them to do that as well."],
	[SCOTT, "One thing. If it says \"ex\" after a Pokémon's name, it's big, it's strong, and whoever knocks it out takes two Prizes. Everybody forgets. It's written on the card. Nobody reads the card."],
	[SCOTT, "You'll want to sit down after all that! You can't. I arranged everything. The gates, the fountain, the queue. I didn't arrange enough chairs."],
	[SCOTT, "The hotel's the round one with the balconies. Say that I sent you. Don't say anything about chairs."],
]
const JOINED := "You've joined the EX League!\nWin matches to earn Battle Points, and spend them in the card shop. Only cards from the EX sets are allowed here."

const HOTEL := [
	[CRESSIDA, "Welcome to the Balcony Hotel! Have you got a booking?"],
	[CRESSIDA, "Oh. Scott sent you. Did he say anything about our chairs?"],
	[CRESSIDA, "He's \"borrowed\" them. All 60. That's why there's four sofas, and nothing in the dining room. We do breakfast in the lift. It's standing only, but there's a mirror."],
	[CRESSIDA, "You're in room 9, for as long as you're in the League. There's a bed, a window, and a place to plug in your kettle."],
	[CRESSIDA, "How did I know about the kettle? It's whistling."],
]
const HOTEL_NOTICE := "You can sleep in room 9. It's up in the lift."

const QUEUE_ONE := [
	[OTTILIE, "Are you joining? Lovely! Stand behind me. What's it for?"],
	[DIGORY, "I thought that YOU knew what it was for."],
	[OTTILIE, "I only joined because you were in it."],
	[MARJORIE, "I've been here since they cut the ribbon. I was HOLDING the ribbon. Nobody's told me that I can go."],
	[CLEMENT, "There's five of us. Five people can't be wrong. Ask the front."],
	[BETTANY, "Don't look at me! I stopped to tie my shoe!"],
	[OTTILIE, "...We can't just leave, though, can we? What if it's good?"],
	[CLEMENT, "I'll save you a place. What do you look like? Never mind, I'll remember the kettle."],
]
const QUEUE_TWO := [
	[OTTILIE, "You're back! You've missed everything. It moved."],
	[DIGORY, "I leaned."],
	[OTTILIE, "It MOVED. Everybody clapped."],
	[CLEMENT, "There's a theory now. Marjorie thinks it's tickets for the final. I think it's soup."],
	[MARJORIE, "It's not soup. I'd smell it. I've got a cold, but I'd smell it."],
	[BETTANY, "A man came up to me yesterday and asked what the queue was for. I said \"you'll see\". I don't know why I said it. I've felt terrible ever since."],
	[MARJORIE, "Here, have one of my sandwiches. And there's a card in with it. I was using it to keep the egg in."],
]
const EGG_CARD := "ex2-86"
const EGG_NOTICE := "Marjorie gave you a card! It only smells a bit of egg."
const QUEUE_THREE := [
	[SCOTT, "Excuse me! Sorry! Is this the queue for the chair?"],
	[OTTILIE, "[!] There's a CHAIR?"],
	[SCOTT, "I put a notice up! \"ONE CHAIR, PLEASE QUEUE HERE.\" It blew into the fountain. I didn't think that anybody had read it."],
	[CLEMENT, "Nobody HAS read it."],
	[SCOTT, "Well, it's come! It's on the other side of the fountain. It's a good one. It's got arms."],
	[BETTANY, "I'm first. I'm FIRST! I'd like to thank my shoes."],
	[MARJORIE, "...I've got six chairs at home, you know. I've never been so excited to sit on one."],
	[DIGORY, "What do we do afterwards?"],
	[OTTILIE, "We go to the back and queue again. Obviously."],
	[CLEMENT, "It was never really about the chair, was it? It was about us."],
	[MARJORIE, "It was a bit about the chair."],
]
const QUEUE_CARD := ["ex1-90", "ex1-90"]
const QUEUE_NOTICE := "Everybody in the queue wanted you to have something, so they put their Energy Searches together. There were two."

const SCORE_ONE := [
	[KEEPER, "[!] Wait! Stop! Don't tell me! New name. I do the board. I'll have a go at spelling it."],
	["", "He writes for quite a long time. It's nearly your name. There's a 7 in it."],
	[KEEPER, "There! Every match on the island goes up here. Somebody wins in the desert, I run there, I ask who won, and I run back."],
	[KEEPER, "There IS a computer. It's very good. It never gets a stitch. But it hasn't got my handwriting, and people like the handwriting. My mum said."],
	[KEEPER, "I used to be a postman. It's the same, but nobody's got a dog."],
]
const SCORE_TWO := [
	[KEEPER, "You beat... one of... the four! Give me... a minute."],
	[KEEPER, "I've put you up a row! That's the row with the good paint."],
	[KEEPER, "I ran there to find out, and it was all over, so I ran back, and I'd forgotten who won. So I ran there again. They made me a tea."],
	[KEEPER, "I've taken out the 7. I'm sorry about the 7."],
]
const SCORE_THREE := [
	[KEEPER, "ALL FOUR! I've had to move everybody down to fit you in. Somebody's fallen off the bottom. I'll post them a card."],
	[SCOTT, "Phineas, that's a marvellous board. How do you get the scores so quickly?"],
	[KEEPER, "I run!"],
	[SCOTT, "All the way there? You don't use the telephone?"],
	[KEEPER, "..."],
	[KEEPER, "What telephone?"],
	[SCOTT, "There's one at every gate. There's one behind the board. It's red. You've hung your coat on it."],
	[KEEPER, "...I've run 900 miles."],
	[SCOTT, "You look wonderful on it."],
]

const RUNWAY := [
	[KEITH, "Evening! Stand there. No, there. If you stand there, you're the end of the runway."],
	[KEITH, "I'm the start of it. I've got the lamp. Wilma sees the lamp, and she lands next to it. That's the whole system."],
	[KEITH, "I asked Scott for proper lights. He said, \"Keith, you ARE the lights.\" I've had it put on a badge."],
	["", "Something's humming, a long way up. It gets louder. Keith lifts the lamp as high as it'll go."],
	[KEITH, "Here she comes. Don't move. She doesn't like it when the runway moves."],
]
const RUNWAY_AFTER := [
	[KEITH, "...Beautiful. Every night. I never get tired of it."],
	[WILMA, "Who was that at the end? I nearly didn't stop. I thought we'd got a longer one."],
	[KEITH, "That's [NAME]. They're a natural."],
	[WILMA, "There was post for you from Port Silver, [NAME]. It just says \"NUMBER 9, WHEREVER YOU'VE GONE. YOU LEFT YOUR WINDOW OPEN.\" And there's a card in it."],
]
const POST_CARD := "ex1-83"
const POST_NOTICE := "You received a card from your old neighbours. They've shut the window."

const CHAIRS_ONE := [
	[SCOTT, "[NAME]! They're here! 400 chairs! I've been signing for boxes all morning!"],
	[SCOTT, "I'll be honest, I expected bigger boxes."],
	["", "Scott opens one. He takes out a chair. He puts it on the palm of his hand."],
	[SCOTT, "..."],
	[SCOTT, "I put the size in. I remember putting the size in. I put 40. I didn't put 40 WHAT."],
	[WILMA, "They're lovely, though. They've got little cushions."],
	[SCOTT, "I've got seats for four hundred mice. Right. I'll send them to the doll shop in Port Silver. You have a couple of these, they were in with the packing."],
]
const CHAIRS_GIFT := ["ex1-80", "ex1-80"]
const CHAIRS_NOTICE := "You received 2 Energy Removal 2. They were stopping the chairs from rattling."
const CHAIRS_TWO := [
	[SCOTT, "The second lot's come! Proper ones! Full size! I measured a man!"],
	[WILMA, "They're flat."],
	[SCOTT, "You put them together yourself. It's easy. It's three pieces and a little key. I've got 400 chairs, and one key."],
	[KEEPER, "I've done six! I ran round and did them all this morning!"],
	[SCOTT, "Phineas, that's brilliant! Can I sit on one?"],
	[KEEPER, "Two of them are tables. One's a sort of ladder."],
	[SCOTT, "And the other three?"],
	[KEEPER, "They're very nice to look at."],
	[SCOTT, "...I'm going to ask everybody to bring their own to the final. Don't tell anybody that it was my idea."],
]


func run_arrive() -> void:
	player.visible = false
	take_over([SCOTT, WILMA, "Pilot Orville"])
	var plane := marker("Plane_Arrival")
	var pilot := add_person(WILMA, plane + Vector2(34, 6), "left")
	player.global_position = plane
	player.visible = true
	player_face("up")
	await fade_out(0.01)
	await title_card(TITLE, 72)
	player.visible = false
	pilot.visible = false
	await _plane_comes_in()
	player.visible = true
	pilot.visible = true
	await fade_in()
	await line(LANDED)
	close_box()
	add_person(SCOTT, marker("Welcome"))
	await come_here(SCOTT, 32.0, 120.0)
	await talk(HELLO)
	var deck := await pick_deck(DECKS, SCOTT, SURE)
	GameState.progress[DECK_KEY] = deck
	await give_deck(DECKS[deck][0], deck)
	pilot.face("up")
	await talk(RULES)
	GameState.set_flag(League.EX_FLAG)
	await notice(JOINED)
	await send_away(SCOTT, marker("Scott"))
	end("arrive")


## All of the runway, with the red plane landing on it. Behind a black sheet before and after.
func _plane_comes_in() -> void:
	var zoom: Vector2 = player.camera.zoom
	PlaneLeavesCutscene.look_at_runway(self)
	fade_in()
	await map.land(LeaguePlane.RED)
	await fade_out()
	player.camera.zoom = zoom
	player.camera.offset = Vector2.ZERO


func run_hotel() -> void:
	call_on(CRESSIDA, marker("Receptionist"))
	await player_walk_path(MapPath.find(map, player.global_position, marker("Reception_Desk")))
	player_face("up")
	await talk(HOTEL)
	await notice(HOTEL_NOTICE)
	end("hotel")


func _join_the_queue() -> void:
	for who: String in QUEUE:
		take_over([who])
		add_person(who, marker(QUEUE[who]))
	await come_to(marker("Queue_End"), marker("Queue_5"))
	for who: String in QUEUE:
		friend(who).face_position(player.global_position)


func run_queue_1() -> void:
	await _join_the_queue()
	await talk(QUEUE_ONE)
	end("queue_1")


func run_queue_2() -> void:
	await _join_the_queue()
	await talk(QUEUE_TWO)
	await give_cards([EGG_CARD], EGG_NOTICE)
	end("queue_2")


func run_queue_3() -> void:
	await _join_the_queue()
	call_on(SCOTT, marker("Scott"))
	await come_here(SCOTT, 36.0, 120.0)
	for who: String in QUEUE:
		friend(who).face_position(friend(SCOTT).global_position)
	await talk(QUEUE_THREE)
	await give_cards(QUEUE_CARD, QUEUE_NOTICE)
	end("queue_3")


func run_scoreboard_1() -> void:
	call_on(KEEPER, marker("Scoreboard_Mark") + Vector2(60, 0))
	await come_here(KEEPER, 30.0, 150.0)
	await talk(SCORE_ONE)
	end("scoreboard_1")


func run_scoreboard_2() -> void:
	call_on(KEEPER, marker("Scoreboard_Mark") + Vector2(60, 0))
	await come_here(KEEPER, 30.0, 150.0)
	await talk(SCORE_TWO)
	end("scoreboard_2")


func run_scoreboard_3() -> void:
	call_on(KEEPER, marker("Scoreboard_Mark") + Vector2(60, 0))
	call_on(SCOTT, marker("Scott"))
	await come_here(KEEPER, 30.0, 150.0)
	await line(SCORE_THREE[0])
	close_box()
	await come_here(SCOTT, 34.0)
	friend(SCOTT).face_position(friend(KEEPER).global_position)
	await talk(SCORE_THREE.slice(1))
	end("scoreboard_3")


func run_runway() -> void:
	call_on(KEITH, marker("Lamp_Man"))
	take_over([WILMA])
	await go_to(KEITH, 40.0)
	await talk(RUNWAY)
	await fade_out()
	await _plane_comes_in()
	add_person(WILMA, player.global_position + Vector2(-30, 8), "right")
	await fade_in()
	await talk(RUNWAY_AFTER)
	await give_cards([POST_CARD], POST_NOTICE)
	end("runway")


func run_chairs_1() -> void:
	call_on(SCOTT, marker("Scott"))
	call_on(WILMA, marker("From_Airfield"))
	await come_here(SCOTT, 32.0, 120.0)
	await line(CHAIRS_ONE[0])
	close_box()
	await come_here(WILMA, 34.0)
	await talk(CHAIRS_ONE.slice(1))
	await give_cards(CHAIRS_GIFT, CHAIRS_NOTICE)
	end("chairs_1")


func run_chairs_2() -> void:
	call_on(SCOTT, marker("Scott"))
	call_on(WILMA, marker("From_Airfield"))
	call_on(KEEPER, marker("Scoreboard_Mark"))
	await come_here(SCOTT, 32.0, 120.0)
	await line(CHAIRS_TWO[0])
	close_box()
	await come_here(WILMA, 34.0)
	await talk(CHAIRS_TWO.slice(1, 3))
	await come_here(KEEPER, 40.0, 150.0)
	await talk(CHAIRS_TWO.slice(3))
	end("chairs_2")
