#!/usr/bin/env python3
"""Render the 500 x 500 Connect IQ Store cover image (art/store_cover_500x500.png).

Run from the project root. Needs cairocffi (pip install cairocffi) and the
Inter font.
"""
import math, cairocffi as cairo
W=H=500
s=cairo.ImageSurface(cairo.FORMAT_ARGB32,W,H); c=cairo.Context(s)
# background gradient
g=cairo.LinearGradient(0,0,0,H); g.add_color_stop_rgb(0,0.035,0.11,0.20); g.add_color_stop_rgb(1,0.04,0.36,0.42)
c.set_source(g); c.paint()
cx,cy,R=250,205,138
# breathing pulse rings
for i,(r,a) in enumerate([(R+70,0.07),(R+46,0.11),(R+24,0.16)]):
    c.set_source_rgba(0.55,0.95,1.0,a); c.set_line_width(10-2*i); c.arc(cx,cy,r,0,2*math.pi); c.stroke()
# soft breath waves at bottom
for k,(amp,yb,al,lw) in enumerate([(14,392,0.20,3),(10,404,0.14,2.5),(18,380,0.10,2)]):
    c.set_source_rgba(0.7,1,1,al); c.set_line_width(lw)
    c.move_to(0,yb)
    for x in range(0,W+1,4): c.line_to(x, yb+amp*math.sin(2*math.pi*(x/W*1.5)+k))
    c.stroke()
# watch case and buttons
c.set_source_rgb(0.16,0.17,0.19)
for ang in (30, -30, 150, 180, 210):  # START, BACK/LAP, LIGHT, UP/MENU, DOWN (as on the Descent Mk2)
    a=math.radians(ang); bx=cx+(R+20)*math.cos(a); by=cy-(R+20)*math.sin(a)
    c.save(); c.translate(bx,by); c.rotate(-a); c.rectangle(-10,-9,22,18); c.fill(); c.restore()
bz=cairo.RadialGradient(cx-40,cy-50,20,cx,cy,R+22); bz.add_color_stop_rgb(0,0.62,0.64,0.67); bz.add_color_stop_rgb(1,0.25,0.26,0.29)
c.set_source(bz); c.arc(cx,cy,R+20,0,2*math.pi); c.fill()
c.set_source_rgb(0.05,0.05,0.06); c.arc(cx,cy,R+5,0,2*math.pi); c.fill()
# screen (white data screen, like BreatheFree's)
c.save(); c.arc(cx,cy,R,0,2*math.pi); c.clip()
c.set_source_rgb(1,1,1); c.paint()
sx=lambda v: cx-R+v*(2*R)/280.0; sy=lambda v: cy-R+v*(2*R)/280.0; sc=2*R/280.0
c.set_source_rgb(0.75,0.42,0.24); c.set_line_width(2*sc)
for y in (99.5,180.5):
    c.move_to(sx(0),sy(y)); c.line_to(sx(280),sy(y)); c.stroke()
c.move_to(sx(140),sy(99.5)); c.line_to(sx(140),sy(180.5)); c.stroke()
def text(t,x,y,size,bold=True,anchor="c",rgb=(0,0,0)):
    c.select_font_face("Inter",cairo.FONT_SLANT_NORMAL,cairo.FONT_WEIGHT_BOLD if bold else cairo.FONT_WEIGHT_NORMAL)
    c.set_font_size(size); xb,yb,tw,th,_,_=c.text_extents(t)
    X = x-tw/2-xb if anchor=="c" else (x-tw-xb if anchor=="r" else x-xb)
    c.set_source_rgb(*rgb); c.move_to(X, y-(yb+th/2)); c.show_text(t)
text("RESP. RATE",sx(140),sy(33),11*sc)
text("6",sx(140),sy(68),46*sc)
text("TIMER",sx(72),sy(116),10.5*sc); text("12:30",sx(72),sy(148),33*sc)
text("STRESS",sx(210),sy(116),10.5*sc); text("14",sx(210),sy(148),33*sc)
text("HEART RATE",sx(140),sy(190),11*sc); text("58",sx(140),sy(236),60*sc)
c.restore()
# subtle glass highlight
hl=cairo.LinearGradient(cx,cy-R,cx,cy); hl.add_color_stop_rgba(0,1,1,1,0.10); hl.add_color_stop_rgba(1,1,1,1,0)
c.set_source(hl); c.arc(cx,cy,R,math.pi,2*math.pi); c.fill()
# title + tagline
text("BreatheFree",250,438,50,rgb=(1,1,1))
c.select_font_face("Inter",cairo.FONT_SLANT_NORMAL,cairo.FONT_WEIGHT_NORMAL)
text("Free-form breathwork & IMT recording",250,476,19,bold=False,rgb=(0.80,0.95,0.97))
s.write_to_png("art/store_cover_500x500.png")
