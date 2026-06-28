#!/usr/bin/env python3
# Render 1-bit Catalog screenshots that match the faithful 4-direction game
# (rotating-world gravity flip).
import os, math, random
from PIL import Image, ImageDraw, ImageFont
OUT = os.environ.get("OUT", "/tmp/gf_art")
os.makedirs(OUT, exist_ok=True)
BLK, WHT = (0, 0, 0), (255, 255, 255)
F = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
def font(s): return ImageFont.truetype(F, s)
CELL = 46

# scene layout (cell i,j -> type) 1=solid 2=grump(danger)
CELLS = {(-3,-3):1,(-2,-3):1,(0,-3):2,(2,-3):1,(3,-3):1,
         (-3,-1):1,(3,-1):2,(-2,-1):2,
         (-3,1):2,(3,1):1,(2,1):1,
         (-3,3):1,(-1,3):1,(1,3):2,(2,3):1,(3,3):1}
COINS = [(0,-1),(1,0),(-1,1),(0,2)]
POWER = (-1,-2,"B")

def render(theta, breaker=False, score="2480", coins="37", banner=None):
    W,H=400,240
    im=Image.new("RGB",(W,H),BLK); d=ImageDraw.Draw(im)
    random.seed(5)
    for _ in range(48):
        x=random.randint(0,W); y=random.randint(0,H); s=random.choice([1,1,2])
        d.rectangle([x,y,x+s,y+s],fill=(110,110,110))
    c,s=math.cos(theta),math.sin(theta)
    def tp(wx,wy): return (200+wx*c-wy*s, 120+wx*s+wy*c)
    def cell_corners(i,j):
        x0,y0=i*CELL-CELL/2+4, j*CELL-CELL/2+4
        x1,y1=i*CELL+CELL/2-4, j*CELL+CELL/2-4
        return [tp(x0,y0),tp(x1,y0),tp(x1,y1),tp(x0,y1)]
    # blocks
    for (i,j),t in CELLS.items():
        pts=cell_corners(i,j)
        if t==1:
            d.polygon(pts,fill=WHT)
        else:
            d.line(pts+[pts[0]],fill=WHT,width=2)
            d.line([pts[0],pts[2]],fill=WHT,width=2)
            d.line([pts[1],pts[3]],fill=WHT,width=2)
    # coins
    for (i,j) in COINS:
        cx,cy=tp(i*CELL,j*CELL); d.ellipse([cx-6,cy-6,cx+6,cy+6],outline=WHT,width=2)
    # power-up
    pi,pj,pl=POWER; cx,cy=tp(pi*CELL,pj*CELL)
    d.polygon([(cx,cy-10),(cx+10,cy),(cx,cy+10),(cx-10,cy)],fill=WHT)
    d.text((cx-3,cy-7),pl,font=font(11),fill=BLK)
    # player at center
    if breaker:
        d.ellipse([200-15,120-15,200+15,120+15],outline=WHT,width=2)
    if breaker:
        d.ellipse([200-10,120-10,200+10,120+10],outline=WHT,width=2)
    else:
        d.ellipse([200-10,120-10,200+10,120+10],fill=WHT)
        d.rectangle([200-5,120-3,200-3,120+1],fill=BLK); d.rectangle([200+3,120-3,200+5,120+1],fill=BLK)
    # HUD
    d.rectangle([0,H-3,W,H],fill=WHT); d.rectangle([0,0,W,3],fill=WHT)
    f=font(11)
    d.text((6,8),"SCORE "+score,font=f,fill=WHT)
    d.text((W-96,8),"COINS "+coins,font=f,fill=WHT)
    if breaker:
        t="BREAKER 4s"; bb=d.textbbox((0,0),t,font=f); d.text((W/2-(bb[2]-bb[0])/2,8),t,font=f,fill=WHT)
    if banner:
        bb=d.textbbox((0,0),banner,font=f); d.text((W/2-(bb[2]-bb[0])/2,40),banner,font=f,fill=WHT)
    # crank indicator bottom-right
    dcx,dcy,r=360,200,16
    d.ellipse([dcx-r,dcy-r,dcx+r,dcy+r],outline=WHT,width=2)
    a=theta-math.pi/2
    d.line([(dcx,dcy),(dcx+math.cos(a)*r,dcy+math.sin(a)*r)],fill=WHT,width=2)
    return im

def save(name,im):
    im.save(f"{OUT}/{name}_400x240.png")
    im.resize((800,480),Image.NEAREST).save(f"{OUT}/{name}_800x480.png")

save("screenshot1-play", render(0.0, banner="WORLD 1 - COTTON CANDY"))
save("screenshot2-rotate", render(0.5, score="5120", coins="58"))
save("screenshot3-breaker", render(0.2, breaker=True, score="8090", coins="71"))
print("done")
