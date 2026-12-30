"""The whole of Holon on the phone: the Mirage Forest, the village, the lake, the crystal island and the cave, joined by the way between them.

    python phone_holon.py        after building any of those maps

Writes Image_Assets/Map_Maps/Holon.png and Map_Data/Holon_Map.json (where each map and each room is on it).
"""
import phone_crystal
import phone_forest
import phone_village
from phone_league import join

FOREST, VILLAGE, LAKE, ISLAND, CAVE = "Holon_Mirage_Forest", "Holon_Village", "Holon_Lake", "Holon_Crystal_Island", "Holon_Crystal_Cave"
SIZE = (1500, 1180)
AT = {FOREST: (280, 60), VILLAGE: (880, 110), LAKE: (976, 660), ISLAND: (504, 720), CAVE: (24, 620)}
NAMES = {FOREST: "Mirage Forest", VILLAGE: "Holon", LAKE: "Holon Lake", ISLAND: "Crystal Island", CAVE: "Crystal Cave"}
ROADS = [((FOREST, 1912, 330), (VILLAGE, 300, 8)), ((VILLAGE, 1424, 1734), (LAKE, 430, 8)), ((LAKE, 1161, 1226), (ISLAND, 684, 1632)), ((ISLAND, 950, 326), (CAVE, 904, 1582))]

if __name__ == "__main__":
    join("Holon", "Holon_Map.json", SIZE, AT, NAMES, ROADS,
         {FOREST: phone_forest.forest, VILLAGE: phone_village.village, LAKE: phone_village.lake, ISLAND: phone_crystal.island, CAVE: phone_crystal.cave}, "phone_holon.py")
