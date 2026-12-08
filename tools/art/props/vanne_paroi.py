"""Volant de vanne peint sur plaque (Grotte de la Marée) : python3 tools/art/props/vanne_paroi.py assets/world/props/prop_vanne_paroi_01.png"""
import math, sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops
S=4; W,H=96,120
def L(v): return int(v*S)
img=Image.new('RGBA',(L(W),L(H)),(0,0,0,0))

def vgrad(size, top, bot):
    w,h=size; g=Image.new('RGBA',size)
    d=ImageDraw.Draw(g)
    for y in range(h):
        t=y/max(1,h-1); d.line([(0,y),(w,y)],fill=tuple(int(top[i]+(bot[i]-top[i])*t) for i in range(4)))
    return g
def hgrad(size, l, m, r):
    w,h=size; g=Image.new('RGBA',size); d=ImageDraw.Draw(g)
    for x in range(w):
        t=x/max(1,w-1)
        a,b,tt=(l,m,t*2) if t<.5 else (m,r,(t-.5)*2)
        d.line([(x,0),(x,h)],fill=tuple(int(a[i]+(b[i]-a[i])*tt) for i in range(4)))
    return g
def paste_masked(src, mask, xy):
    img.alpha_composite(Image.composite(src, Image.new('RGBA',src.size,(0,0,0,0)), mask), xy)

# shadow on wall
sh=Image.new('L',img.size,0); ImageDraw.Draw(sh).rounded_rectangle([L(14),L(14),L(82),L(84)],radius=L(10),fill=150)
sh=sh.filter(ImageFilter.GaussianBlur(L(4)))
img.alpha_composite(Image.composite(Image.new('RGBA',img.size,(6,10,20,255)),Image.new('RGBA',img.size,(0,0,0,0)),sh))

# vertical pipe going down into the floor
px0,px1=L(40),L(56); py0,py1=L(60),L(H)
pipe=hgrad((px1-px0,py1-py0),(40,46,58,255),(128,138,152,255),(34,40,52,255))
m=Image.new('L',pipe.size,255); paste_masked(pipe,m,(px0,py0))
# pipe flange near bottom
fl=hgrad((L(24),L(7)),(46,52,64,255),(150,158,170,255),(40,46,58,255))
img.alpha_composite(fl,(L(36),L(104)))
d=ImageDraw.Draw(img)
for bx in (39,57): d.ellipse([L(bx-1.6),L(106.2),L(bx+1.6),L(109.4)],fill=(190,196,204,255))

# riveted plate
pw,ph=L(64),L(62); pl=vgrad((pw,ph),(96,106,122,255),(46,52,66,255))
pm=Image.new('L',(pw,ph),0); ImageDraw.Draw(pm).rounded_rectangle([0,0,pw-1,ph-1],radius=L(7),fill=255)
paste_masked(pl,pm,(L(16),L(14)))
# bevel: light top edge, dark bottom edge
bev=Image.new('RGBA',img.size,(0,0,0,0)); bd=ImageDraw.Draw(bev)
bd.rounded_rectangle([L(16),L(14),L(80)-1,L(76)-1],radius=L(7),outline=(24,28,38,255),width=L(1.6))
bd.arc([L(16.8),L(14.8),L(30),L(28)],180,270,fill=(170,180,196,255),width=L(1.2))
bd.line([L(23),L(15.4),L(73),L(15.4)],fill=(170,180,196,255),width=L(1.2))
img.alpha_composite(bev)
for rx,ry in ((22,20),(74,20),(22,70),(74,70)):
    d.ellipse([L(rx-2.4),L(ry-2.4),L(rx+2.4),L(ry+2.4)],fill=(30,34,44,255))
    d.ellipse([L(rx-2),L(ry-2.2),L(rx+1.6),L(ry+1.2)],fill=(160,168,182,255))
# stem collar
cx,cy=48,45
d.ellipse([L(cx-9),L(cy-9),L(cx+9),L(cy+9)],fill=(28,32,42,255))
col=vgrad((L(16),L(16)),(150,160,174,255),(60,66,80,255)); cm=Image.new('L',col.size,0); ImageDraw.Draw(cm).ellipse([0,0,L(16)-1,L(16)-1],fill=255)
paste_masked(col,cm,(L(cx-8),L(cy-8)))

# handwheel (red) : ring + 3 spokes + hub, drawn in a layer then shaded
R_out,R_in=21,16.5
wl=Image.new('L',img.size,0); wd=ImageDraw.Draw(wl)
wd.ellipse([L(cx-R_out),L(cy-R_out),L(cx+R_out),L(cy+R_out)],fill=255)
wd.ellipse([L(cx-R_in),L(cy-R_in),L(cx+R_in),L(cy+R_in)],fill=0)
for k in range(3):
    a=math.radians(-90+k*120+15)
    wd.line([L(cx),L(cy),L(cx+math.cos(a)*(R_in+1)),L(cy+math.sin(a)*(R_in+1))],fill=255,width=L(4.2))
wd.ellipse([L(cx-5.5),L(cy-5.5),L(cx+5.5),L(cy+5.5)],fill=255)
# drop shadow of the wheel onto the plate
ws=wl.filter(ImageFilter.GaussianBlur(L(1.6))); ws=ImageChops.offset(ws,L(1.5),L(3))
img.alpha_composite(Image.composite(Image.new('RGBA',img.size,(10,12,20,200)),Image.new('RGBA',img.size,(0,0,0,0)),ws.point(lambda v:int(v*.75))))
# red shading : top-left light
red=Image.new('RGBA',img.size); rd=red.load()
w,h=img.size
for y in range(L(cy-R_out-1),L(cy+R_out+1)):
    for x in range(L(cx-R_out-1),L(cx+R_out+1)):
        dx,dy=(x/S-cx),(y/S-cy); t=max(0,min(1,(dx*0.55+dy*0.85)/R_out*0.5+0.5))
        r=int(214-(214-112)*t); g=int(58-(58-22)*t); b=int(48-(48-26)*t)
        rd[x,y]=(r,g,b,255)
paste_masked(red,wl,(0,0))
# rim dark outline + highlight arc
ol=wl.filter(ImageFilter.MaxFilter(5)); edge=ImageChops.subtract(ol,wl)
img.alpha_composite(Image.composite(Image.new('RGBA',img.size,(52,14,16,255)),Image.new('RGBA',img.size,(0,0,0,0)),edge))
d=ImageDraw.Draw(img)
d.arc([L(cx-R_out+1.6),L(cy-R_out+1.6),L(cx+R_out-1.6),L(cy+R_out-1.6)],200,290,fill=(255,170,150,230),width=L(1.3))
d.arc([L(cx-R_out+1.6),L(cy-R_out+1.6),L(cx+R_out-1.6),L(cy+R_out-1.6)],20,70,fill=(140,30,30,200),width=L(1))
# hub cap
d.ellipse([L(cx-3.2),L(cy-3.2),L(cx+3.2),L(cy+3.2)],fill=(70,76,90,255))
d.ellipse([L(cx-2.4),L(cy-2.6),L(cx+1.4),L(cy+1.0)],fill=(190,198,210,255))
# wear spots
for x,y in ((31,36),(62,52),(40,63)):
    d.ellipse([L(x-1),L(y-0.6),L(x+1),L(y+0.6)],fill=(150,96,84,160))

out=img.resize((W,H),Image.LANCZOS)
out.save(sys.argv[1])

