"""Builds Port Silver itself, its lake and rooms, the train and the island huts from room_kit, town_kit and room_props.

    py -3 Scripts/Utilities/Room_Builder/build_rooms.py [map ...]        (no names = every one)
    py -3 Scripts/Utilities/Room_Builder/build_rooms.py --look FOLDER [map ...]   pictures only, rooms at 3x

Saving a map writes its tile sheets and its scene (collision, doors, lights, markers), the spawn point in
its map script, the people with a spot of their own in Characters/<map>.json and what its signs say in
Interactables_Data.json. Import afterwards.
"""
import glob
import importlib
import os
import sys

import room_props

room_props.load()

import halls
import map_ex_hub
import map_goldridge
import map_silver_city
import map_silver_lake
import map_southern_island
import rooms_arena
import rooms_ex
import rooms_goldridge
import rooms_hotel
import rooms_silver
import rooms_train
import town_kit
from room_kit import Image

ROOMS = dict(map_goldridge.MAPS)
ROOMS.update(map_ex_hub.MAPS)
ROOMS.update(map_silver_city.MAPS)
ROOMS.update(map_silver_lake.MAPS)
ROOMS.update(map_southern_island.MAPS)
ROOMS.update(rooms_hotel.ROOMS)
ROOMS.update(rooms_goldridge.ROOMS)
ROOMS.update(rooms_ex.ROOMS)
ROOMS.update(rooms_train.ROOMS)
ROOMS.update(rooms_silver.ROOMS)
ROOMS.update(rooms_arena.ROOMS)
for path in sorted(glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), "area_*.py"))):   # one file for each area of the EX League and Holon
    try:
        ROOMS.update(importlib.import_module(os.path.basename(path)[:-3]).MAPS)
    except SyntaxError as broken:        # somebody is in the middle of changing it
        print("LEFT OUT", broken)


def look(room, folder):
    if isinstance(room, town_kit.Town):
        spots = [m[1:3] for m in room.markers] + [p[1:3] for p in room.people] + [room.spawn]
        town_kit.picture(room, spots).convert("RGB").save("%s/%s.png" % (folder, room.name))
        return
    whole = Image.new("RGBA", (room.w, room.h), (24, 24, 32, 255))
    whole.alpha_composite(room.ground)
    body = Image.new("RGBA", (12, 21), (226, 60, 120, 170))
    for name, x, y, parent in room.markers + room.people + [("spawn",) + room.spawn + (".",)]:
        whole.alpha_composite(body, (max(0, round(x) - 6), max(0, round(y) - 9)))
    whole.alpha_composite(room.over)
    whole.resize((room.w * 3, room.h * 3), Image.NEAREST).convert("RGB").save("%s/%s.png" % (folder, room.name))


if __name__ == "__main__":
    args = sys.argv[1:]
    folder = ""
    if args[:1] == ["--look"]:
        folder, args = args[1], args[2:]
    for name in args or ROOMS:
        room = ROOMS[name]()
        if folder:
            look(room, folder)
        else:
            room.save()
        print(name, room.w, room.h)
        for who, hidden in halls.covered(room):
            print("    COVERED", who, "%d%%" % hidden)
        print("    in something solid:", ", ".join(halls.standing_in(room)) or "nobody")
