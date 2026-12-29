"""The carriage of the Silver line."""
import os

import railway
from room_kit import PROJECT, Room, on_top
from room_parts import hatbox, shelf_board, suitcase
from room_props import P


def train():
    r = Room("Train_Interior", 26, 10, wall=(11, 15), floor=(8, 30), wall_rows=4)
    railway.carriage(r)
    railway.save_views()
    # the luggage rack: every bag is a picture of its own, because people take them down (Train_Ride_Cutscene.gd)
    r.hang(shelf_board(118), 268, 15)
    black = (40, 40, 56)
    x = 214
    for owner, colour, bag in (("Alexander", "Brown", suitcase((150, 90, 60))), ("Passenger_4", "Green", suitcase((86, 132, 92))),
                               ("Ellie", "Pink", hatbox((206, 110, 150))), ("Passenger_Asleep", "Black", suitcase(black)),
                               ("Player", "Black", suitcase(black)), ("Passenger_2", "Red", suitcase((178, 78, 66))),
                               ("Olly", "Blue", suitcase((74, 112, 160)))):
        bag.save(os.path.join(PROJECT, "Image_Assets", "Map_Objects", "Train_Bags", colour + ".png"))
        r.marker("Bag_" + owner, x + bag.width / 2, 15 - bag.height / 2)
        x += bag.width + 1
    r.marker("Luggage_Rack", 268, 50)
    r.marker("Thief_Enter", 28, 76)
    r.marker("Thief_Exit", 388, 76)
    # the middle of the two doors to the platform
    r.marker("Door_Left", 17, 36)
    r.marker("Door_Right", 399, 36)
    # seats four and four about a table
    for x in (76, 208, 340):
        r.stand(on_top(P["table_pale"], *([(P["plate"], 5, 14), (P["pie"], 21, 28)] if x == 208 else [(P["coffee"], 12, 20)] if x == 76 else [(P["fruit"], 12, 22)])), x, 146, tall=False)
    r.marker("Seat_Player", 180, 112)
    r.marker("Seat_Olly", 236, 112)
    r.marker("Seat_Ellie", 236, 136)
    r.marker("Seat_Alexander", 180, 136)
    # the other passengers turn up in the city later on; one of them sleeps through it all under the bags
    for i, (x, y) in enumerate(((48, 112), (104, 112), (48, 136), (104, 136))):
        r.marker("Passenger_%d" % (i + 1), x, y)
    r.marker("Passenger_Asleep", 368, 112)
    r.spawn = (180, 112)
    r.stand(P["bin"], 25, 148, depth=12)
    r.stand(P["extinguisher"], 392, 150, depth=8)
    for x in (76, 208, 340):
        r.light(x, 70)
    return r


ROOMS = {"Train_Interior": train}
