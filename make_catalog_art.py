#!/usr/bin/env python3
# Renders 1-bit Playdate-style Catalog art for Gravity Flip.
import os, math
from PIL import Image, ImageDraw, ImageFont

OUT = os.environ.get("OUT", "/tmp/gf_art")
os.makedirs(OUT, exist_ok=True)
BLK = (0, 0, 0)
WHT = (255, 255, 255)
FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

def font(sz): return ImageFont.truetype(FB, sz)

def grump_tile(w, h):
    im = Image.new("RGB", (w, h), BLK)
    d = ImageDraw.Draw(im)
    for i in range(-h, w, 6):
        d.line([(i, 0), (i + h, h)], fill=(70, 70, 70), width=1)
    d.rectangle([1, 1, w - 2, h - 2], outline=WHT, width=2)
    # angry face near top
    d.rectangle([5, 6, 8, 9], fill=WHT); d.rectangle([w - 9, 6, w - 6, 9], fill=WHT)
    d.line([(3, 4), (10, 8)], fill=WHT, width=2)
    d.line([(w - 3, 4), (w - 10, 8)], fill=WHT, width=2)
    d.line([(6, 18), (w - 6, 14)], fill=WHT, width=2)
    return im

def player(d, x, y, breaker=False):
    if breaker:
        d.ellipse([x - 9, y - 9, x + 31, y + 31], outline=WHT, width=2)
    d.rounded_rectangle([x, y, x + 22, y + 22], radius=5, fill=WHT)
    d.rectangle([x + 6, y + 7, x + 8, y + 10], fill=BLK)
    d.rectangle([x + 13, y + 7, x + 15, y + 10], fill=BLK)
    if breaker:
        d.ellipse([x + 8, y + 13, x + 14, y + 19], outline=BLK, width=2)
    else:
        d.line([(x + 6, y + 16), (x + 16, y + 16)], fill=BLK, width=2)

def coin(d, cx, cy):
    d.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], outline=WHT, width=2)
    d.rectangle([cx - 1, cy - 3, cx + 1, cy + 3], fill=WHT)

def crank(d, cx, cy, r, ang_deg=205):
    a = math.radians(ang_deg)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=WHT, width=2)
    hx = cx + math.sin(a) * r; hy = cy - math.cos(a) * r
    d.line([(cx, cy), (hx, hy)], fill=WHT, width=2)
    d.ellipse([hx - 4, hy - 4, hx + 4, hy + 4], fill=WHT)

def starfield(d, w, h, seed=7):
    import random; random.seed(seed)
    for _ in range(46):
        x = random.randint(0, w); y = random.randint(0, h); s = random.choice([1, 1, 2])
        d.rectangle([x, y, x + s, y + s], fill=(120, 120, 120))

def screen(scene):
    W, H = 400, 240
    im = Image.new("RGB", (W, H), BLK)
    d = ImageDraw.Draw(im)
    starfield(d, W, H)
    d.rectangle([0, H - 3, W, H], fill=WHT); d.rectangle([0, 0, W, 3], fill=WHT)
    f = font(11)
    if scene == "play":
        im.paste(grump_tile(30, 78), (190, H - 78))
        im.paste(grump_tile(26, 64), (150, 0))
        coin(d, 250, 70)
        player(d, 70, H - 22 - 22)
        d.text((6, 8), "SCORE 1240", font=f, fill=WHT)
        d.text((W - 96, 8), "COINS 14", font=f, fill=WHT)
        crank(d, 352, 186, 26, 200)
    elif scene == "up":
        im.paste(grump_tile(28, 70), (160, 0))
        im.paste(grump_tile(30, 84), (290, H - 84))
        coin(d, 220, H - 60)
        player(d, 70, 0 + 0 + 0)  # on ceiling
        d.text((6, 8), "SCORE 2080", font=f, fill=WHT)
        d.text((W - 96, 8), "COINS 21", font=f, fill=WHT)
        crank(d, 352, 186, 26, 18)
    elif scene == "breaker":
        # shattered grump shards
        cx, cy = 210, 150
        for k in range(6):
            ang = k * math.pi / 3
            sx = cx + math.cos(ang) * 22; sy = cy + math.sin(ang) * 22
            d.rectangle([sx, sy, sx + 3, sy + 3], fill=WHT)
        im.paste(grump_tile(28, 70), (300, H - 70))
        player(d, 150, 120, breaker=True)
        d.text((6, 8), "SCORE 3105", font=f, fill=WHT)
        d.text((W / 2 - 34, 8), "BREAKER! 4s", font=f, fill=WHT)
        crank(d, 352, 186, 26, 200)
    return im

def save_screen(name, scene):
    im = screen(scene)
    im.save(f"{OUT}/{name}_400x240.png")
    im.resize((800, 480), Image.NEAREST).save(f"{OUT}/{name}_800x480.png")

def wordmark(text, sz, flip=False):
    f = font(sz)
    tmp = Image.new("RGB", (10, 10), BLK)
    bb = ImageDraw.Draw(tmp).textbbox((0, 0), text, font=f)
    w, h = bb[2] - bb[0] + 8, bb[3] - bb[1] + 8
    im = Image.new("RGB", (w, h), BLK)
    ImageDraw.Draw(im).text((4 - bb[0], 4 - bb[1]), text, font=f, fill=WHT)
    if flip: im = im.rotate(180)
    return im

def paste_keyed(dst, src, pos):
    # paste using white-on-black: treat black as transparent
    mask = src.convert("L").point(lambda p: 255 if p > 30 else 0)
    dst.paste(src, pos, mask)

def card():
    W, H = 350, 155
    im = Image.new("RGB", (W, H), BLK); d = ImageDraw.Draw(im)
    starfield(d, W, H, seed=3)
    # characters
    im.paste(grump_tile(34, 34), (24, 26))
    p = Image.new("RGB", (26, 26), BLK); player(ImageDraw.Draw(p), 2, 2); paste_keyed(im, p, (292, 30))
    g2 = grump_tile(30, 30); paste_keyed(im, g2, (300, 96))
    coin(d, 40, 120)
    # wordmark
    gw = wordmark("GRAVITY", 40); fw = wordmark("FLIP", 40, flip=True)
    paste_keyed(im, gw, (W // 2 - gw.width // 2, 30))
    paste_keyed(im, fw, (W // 2 - fw.width // 2, 74))
    d.rectangle([W // 2 - 70, 126, W // 2 + 70, 144], fill=BLK)
    sub = "CRANK EDITION"; sf = font(12)
    sbb = d.textbbox((0, 0), sub, font=sf)
    d.text((W // 2 - (sbb[2] - sbb[0]) // 2, 128), sub, font=sf, fill=(190, 190, 190))
    im.save(f"{OUT}/catalog-card_350x155.png")
    im.resize((700, 310), Image.NEAREST).save(f"{OUT}/catalog-card_700x310.png")

def icon():
    for sz in (96, 32):
        im = Image.new("RGB", (sz, sz), BLK); d = ImageDraw.Draw(im)
        s = sz / 96
        # one happy player block + small grump + coin
        d.rounded_rectangle([18*s, 22*s, 60*s, 64*s], radius=8*s, fill=WHT)
        d.rectangle([30*s, 36*s, 36*s, 44*s], fill=BLK); d.rectangle([46*s, 36*s, 52*s, 44*s], fill=BLK)
        d.line([(30*s, 54*s), (52*s, 54*s)], fill=BLK, width=max(2, int(3*s)))
        d.rectangle([64*s, 58*s, 82*s, 76*s], outline=WHT, width=max(2, int(2*s)))
        d.ellipse([16*s, 70*s, 28*s, 82*s], outline=WHT, width=max(2, int(2*s)))
        im.save(f"{OUT}/icon_{sz}x{sz}.png")

save_screen("screenshot1-play", "play")
save_screen("screenshot2-gravity-up", "up")
save_screen("screenshot3-breaker", "breaker")
card(); icon()
print("done ->", OUT)
print("\n".join(sorted(os.listdir(OUT))))
