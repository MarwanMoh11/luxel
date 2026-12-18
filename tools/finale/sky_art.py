"""FINALE SKYFALL art: Bell Isle seen from far above (night and dawn), built from the island's own painted ground.
Writes luxel/finale/sky/art/bell_isle_far_night.png and bell_isle_far_dawn.png (palette-true, nearest-filter art).
Run: uv run --no-project --with pillow python tools/finale/sky_art.py"""
from PIL import Image, ImageDraw, ImageFilter
import json
import math
import random
import os
PAL = {"void": "0d0b1e", "night": "211a3b", "dusk": "3d2c5c", "plum": "6a3d6f", "wine": "a0466a", "coral": "e2725b",
       "apricot": "f5a96a", "gold": "ffd98c", "cream": "fff4dc", "pine": "1d3d4c", "teal": "2b6b68", "jade": "4c9e78",
       "lime": "a3cf7d", "deep": "263873", "blue": "3e6db0", "sky": "78a9da", "ice": "c7e5ef", "mauve": "8a6e91",
       "stone": "c2a7ae", "rose": "ec9fa8"}
RGB = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) for k, v in PAL.items()}
SRC = "luxel/art/islands/1/overworld_ground.png"
OUT = "luxel/finale/sky/art"
MAP = "luxel/islands/1/overworld.json"


def nearest(c, keys):
    return min(keys, key=lambda k: sum((a - b) ** 2 for a, b in zip(c, RGB[k])))


def grade(img, mul, add, keys):
    out = Image.new("RGBA", img.size)
    src = img.load(); dst = out.load()
    cache = {}
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = src[x, y]
            if a < 128:
                dst[x, y] = (0, 0, 0, 0)
                continue
            c = (min(255, int(r * mul[0] + add[0])), min(255, int(g * mul[1] + add[1])), min(255, int(b * mul[2] + add[2])))
            q = (c[0] // 6, c[1] // 6, c[2] // 6)
            if q not in cache:
                cache[q] = RGB[nearest(c, keys)]
            dst[x, y] = cache[q] + (255,)
    return out


def box(d, xy, color):
    d.rectangle(xy, fill=RGB[color])


def poly(d, xy, color):
    d.polygon(xy, fill=RGB[color])


def oval(d, xy, color):
    d.ellipse(xy, fill=RGB[color])


def island(world):
    # An oblique view down at the same roads, bridges, coast and buildings. Feather the
    # offshore water into open sky with an ordered pixel pattern, leaving no map edges.
    src = Image.open(SRC).convert("RGBA")
    small = src.resize((256, 108), Image.Resampling.BOX)
    night = grade(small, (0.48, 0.47, 0.64), (0, 0, 10), ["void", "night", "dusk", "plum", "deep", "pine", "teal"])
    dawn = grade(small, (1.12, 0.92, 0.8), (24, 14, 7), ["night", "dusk", "plum", "wine", "coral", "apricot", "gold",
                                                    "teal", "jade", "lime", "pine", "stone", "mauve", "rose", "blue", "sky", "deep"])
    mask = small.convert("L").point(lambda v: 255 if v > 50 else 0).filter(ImageFilter.MedianFilter(5))
    mask = mask.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(2))
    for x in range(small.width):
        for y in range(small.height):
            edge = min(x, y, small.width - x - 1, small.height - y - 1)
            cover = min(mask.getpixel((x, y)), edge * 36)
            if cover <= ((x % 2) * 2 + ((x + y) % 2)) * 64 + 27:
                for img in (night, dawn):
                    img.putpixel((x, y), (0, 0, 0, 0))
    for sky, light in ((night, False), (dawn, True)):
        pic = Image.new("RGBA", (320, 180))
        pic.paste(sky, (32, 38))
        d = ImageDraw.Draw(pic)
        # Silhouettes give the island a skyline at the end of the roads.
        shade, mid, edge = ("plum", "wine", "apricot") if light else ("void", "night", "dusk")
        for it in world["scenery"]:
            x, y = project(it["pos"])
            if "tree" in it["prop"] or "willow" in it["prop"]:
                box(d, (x - 1, y - 5, x, y), shade)
                oval(d, (x - 3, y - 8, x + 3, y - 3), shade)
                oval(d, (x - 1, y - 8, x + 3, y - 5), "jade" if light else "pine")
                box(d, (x + 1, y - 8, x + 2, y - 7), "lime" if light else "teal")
        for x, y, w, h in [(154, 60, 4, 9), (166, 60, 4, 11), (160, 59, 6, 16), (131, 122, 4, 5), (186, 122, 4, 5)]:
            box(d, (x-w//2, y-h, x+w//2, y), shade)
            box(d, (x, y-h, x+w//2, y), mid)
            poly(d, [(x-w, y-h), (x, y-h-6), (x+w, y-h)], shade)
            poly(d, [(x, y-h), (x, y-h-6), (x+w, y-h)], mid)
            box(d, (x+w//2, y-h+1, x+w//2, y-1), edge)
            box(d, (x-1, y-h+2, x, y-h+4), "gold" if light else "void")
        pic.save(os.path.join(OUT, "bell_isle_far_" + ("dawn" if light else "night") + ".png"))


def project(pos):
    return round(32 + pos[0] / 5), round(38 + pos[1] * 0.15)


def lamps(world):
    # Real lamps and beacons first. Spread the rest along inhabited roads using farthest-point sampling.
    homes = [project(it["pos"]) for it in world["interactables"] if it["id"].startswith(("lamp_", "beacon_", "ws_", "bell_", "rest_"))]
    routes = world["ground_plan"]
    points = [project(point) for k in ("main_roads", "side_roads") for road in routes[k].values() for point in road]
    while len(homes) < 48:
        pick = max(points, key=lambda p: min(math.dist(p, h) for h in homes))
        homes.append(pick)
        points.remove(pick)
    assert len(set(homes)) == 48
    with open(os.path.join(OUT, "../sky_homes.gd"), "w") as out:
        out.write("extends RefCounted\n## Projected Bell Isle addresses from tools/finale/sky_art.py.\nconst HOMES: Array[Vector2] = [\n")
        for i in range(0, 48, 4):
            out.write("\t" + ", ".join(f"Vector2({x}, {y})" for x, y in homes[i:i+4]) + ",\n")
        out.write("]\n")


def cloud_atlas():
    # Six distinct overlapping silhouettes. Single atlas blits instead of thousands of translucent rects.
    atlas = Image.new("RGBA", (112 * 3, 36 * 4))
    for day in (0, 1):
        rng = random.Random(912)
        dark, body, rim, glint = ("plum", "wine", "coral", "gold") if day else ("night", "deep", "blue", "sky")
        for i in range(6):
            img = Image.new("RGBA", (112, 36))
            d = ImageDraw.Draw(img)
            width = [64, 84, 104, 42, 54, 60][i]
            for j in range(8):
                x = 56 + int(width * (j - 3.5) * .105)
                r = int(width * (.075 + .11 * math.sin(j / 7 * math.pi)) * rng.uniform(.7, 1.1))
                y = 23 - rng.randrange(1, 6) - int(.21 * r)
                for dy, color in ((-1, glint), (0, rim), (2, body), (6, dark)):
                    oval(d, (x-r, y-r + min(dy, r), x+r, y + r//2), color)
            img.paste((0, 0, 0, 0), (0, 27, 112, 36))
            for j in range(14):
                x = rng.randrange(56-width//2, 56+width//2-7)
                y = rng.randrange(23, 31)
                box(d, (x, y, x+rng.randrange(4, 11), y+1), dark if j % 4 else body)
            atlas.paste(img, (112 * (i % 3), 36 * (2 * day + i//3)))
    atlas.save(os.path.join(OUT, "clouds.png"))


def maw():
    # The bell in extreme foreshortening. A hinged brass lip, black enamel, broken teeth and a split crown.
    img = Image.new("RGBA", (272, 100))
    d = ImageDraw.Draw(img)
    poly(d, [(13,57), (41,14), (79,4), (185,4), (223,14), (259,57)], "void")
    for side in (-1, 1):
        for i in range(4):
            x = 136 + side * (19 + 23 * i)
            poly(d, [(x-11,22), (x-4,5+i*3), (x+9,4+i*3), (x+12,23)], "plum")
            box(d, (x-4, 6+i*3, x+7, 7+i*3), "apricot")
    for rx, ry, dy, color in [(132,44,0,"void"), (130,42,0,"plum"), (127,40,0,"wine"), (125,38,1,"apricot"),
                               (123,36,1,"night"), (118,34,1,"dusk"), (115,33,1,"void"), (96,26,2,"night"), (85,22,3,"void")]:
        oval(d, (136-rx, 53-ry+dy, 136+rx, 53+ry+dy), color)
    for i in range(44):
        a = math.tau * (i+.5) / 44
        x, y = round(136 + 119*math.cos(a)), round(54 + 34*math.sin(a))
        length = [6, 11, 8, 15, 7][i % 5]
        tip = (round(x - length * math.cos(a)), round(y - length * math.sin(a)))
        side = round(6 * math.sin(a)), round(3 * math.cos(a))
        poly(d, [(x-side[0], y+side[1]), (x+side[0], y-side[1]), tip], "mauve")
        poly(d, [(x-side[0], y+side[1]), (x, y), tip], "stone" if i % 5 else "apricot")
        x, y = round(136 + 128*math.cos(a)), round(53 + 40*math.sin(a))
        box(d, (x-1,y-1,x+1,y), "gold" if i % 3 else "plum")
    for s in (-1, 1):
        for j in range(3):
            x = 136 + s * (36 + 24*j)
            poly(d, [(x,10), (x-4*s,19), (x+3*s,18), (x-2*s,25), (x+7*s,16), (x,17)], "coral")
    img.save(os.path.join(OUT, "maw.png"))


def sea():
    rng = random.Random(57)
    pic = Image.new("RGBA", (480, 200))
    d = ImageDraw.Draw(pic)
    for top, color in [(0, "dusk"), (27, "plum"), (49, "wine"), (62, "coral"), (78, "apricot"), (86, "gold")]:
        box(d, (0,top,479,95), color)
    oval(d, (285, 58, 331, 104), "gold")
    oval(d, (289, 62, 327, 100), "cream")
    for _ in range(28):
        x, y = rng.randrange(480), rng.randrange(40, 89)
        width = rng.randrange(8, 64)
        box(d, (x, y, x+width, y+1), "wine" if y < 62 else "coral")
        box(d, (x+5, y+2, x+width-2, y+2), "apricot" if y < 62 else "gold")
    for x in range(0, 480, 2):
        y = round(94 - max(0, 1 - abs(x - 152)/94)* (12 + 7*math.sin(x*.085) + rng.random()*4) - max(0, x-340)*.12)
        box(d, (x,y,x+1,96), "plum")
    for top, color in [(95,"apricot"),(97,"wine"),(102,"plum"),(110,"deep"),(120,"night"),(143,"void")]:
        box(d, (0,top,479,199), color)
    for i in range(380):
        y = rng.randrange(96,173)
        x = rng.randrange(480)
        length = rng.randrange(2, 13)
        if y < 144 and abs(x-308) < (y-94)*0.4 + 18:
            color = "gold" if i % 2 else "apricot"
        else:
            color = "coral" if y < 110 else ("blue" if y < 120 else ("deep" if y < 143 else "night"))
        box(d, (x,y,x+length,y+int(i % 3 == 0)), color)
    pic.save(os.path.join(OUT, "sea.png"))
    crown = Image.new("RGBA", (40, 32))
    d = ImageDraw.Draw(crown)
    poly(d, [(1,5),(9,11),(13,2),(20,10),(27,1),(31,12),(38,6),(34,26),(6,26)], "void")
    poly(d, [(3,9),(11,15),(13,5),(20,14),(27,5),(30,16),(36,10),(32,23),(8,23)], "wine")
    poly(d, [(3,9),(11,15),(13,5),(20,14),(27,5),(30,16),(36,10),(29,19),(26,10),(20,18),(14,10),(11,18)], "apricot")
    for x in (11,20,29):
        box(d,(x-1,18,x+1,20),"gold")
    for y, color in [(22,"plum"),(24,"gold"),(26,"night"),(28,"void")]:
        box(d,(5,y,35,y+1), color)
    crown.save(os.path.join(OUT, "crown.png"))


def main():
    with open(MAP) as f:
        world = json.load(f)
    island(world)
    lamps(world)
    cloud_atlas()
    # maw() retired: MAWFIX draws the Keeper's own mouth from his sheet (luxel/finale/sky/sky_maw.gd)
    sea()
    for file in os.listdir(OUT):
        if file.endswith(".png"):
            pic = Image.open(os.path.join(OUT, file)).convert("RGBA")
            assert all(c[:3] in RGB.values() for _, c in pic.getcolors(1024) if c[3])
            print(file, pic.size, "palette OK")


if __name__ == "__main__":
    main()
