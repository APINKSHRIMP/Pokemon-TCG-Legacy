"""Builds the rooms of Port Silver, the train and the island huts from room_kit and room_props.

    py -3 Scripts/Utilities/Room_Builder/build_rooms.py [room ...]        (no names = every room)
    py -3 Scripts/Utilities/Room_Builder/build_rooms.py --look FOLDER [room ...]   pictures only, 3x

Saving a room writes its tile sheet and its scene (collision, doors, lights, markers), the spawn point in
its map script and the people with a spot of their own in Characters/<map>.json. Import afterwards.
"""
import sys

import room_props

room_props.load()

import rooms_hotel
import rooms_town
from room_kit import Image

ROOMS = {}
ROOMS.update(rooms_hotel.ROOMS)
ROOMS.update(rooms_town.ROOMS)


def look(room, folder):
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
