#!/usr/bin/env python3
"""Render the 1440 x 720 Connect IQ Store hero image (art/store_hero_1440x720.png),
in the same style as the cover image.

Run from the project root. Needs cairocffi (pip install cairocffi) and the
Inter font.
"""
import math, cairocffi as cairo

W, H = 1440, 720
s = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
c = cairo.Context(s)

def font(bold):
    c.select_font_face("Inter", cairo.FONT_SLANT_NORMAL,
                       cairo.FONT_WEIGHT_BOLD if bold else cairo.FONT_WEIGHT_NORMAL)

def text(t, x, y, size, bold=True, anchor="c", rgb=(0, 0, 0)):
    font(bold); c.set_font_size(size)
    xb, yb, tw, th, _, _ = c.text_extents(t)
    X = x - tw / 2 - xb if anchor == "c" else (x - tw - xb if anchor == "r" else x - xb)
    c.set_source_rgb(*rgb); c.move_to(X, y - (yb + th / 2)); c.show_text(t)

# Background: same navy-to-teal gradient as the cover, running diagonally
g = cairo.LinearGradient(0, 0, W * 0.6, H)
g.add_color_stop_rgb(0, 0.035, 0.11, 0.20); g.add_color_stop_rgb(1, 0.04, 0.36, 0.42)
c.set_source(g); c.paint()

# Breath waves across the bottom
for k, (amp, yb, al, lw) in enumerate([(22, 600, 0.20, 4), (16, 618, 0.14, 3), (28, 584, 0.10, 2.5)]):
    c.set_source_rgba(0.7, 1, 1, al); c.set_line_width(lw)
    c.move_to(0, yb)
    for x in range(0, W + 1, 4):
        c.line_to(x, yb + amp * math.sin(2 * math.pi * (x / W * 2.2) + k))
    c.stroke()

# Watch on the right, with breathing pulse rings
cx, cy, R = 1060, 330, 215
for i, (r, a) in enumerate([(R + 110, 0.07), (R + 72, 0.11), (R + 38, 0.16)]):
    c.set_source_rgba(0.55, 0.95, 1.0, a); c.set_line_width(14 - 3 * i)
    c.arc(cx, cy, r, 0, 2 * math.pi); c.stroke()
c.set_source_rgb(0.16, 0.17, 0.19)
for ang in (30, -30, 150, 180, 210):  # START, BACK/LAP, LIGHT, UP/MENU, DOWN (as on the Descent Mk2)
    a = math.radians(ang); bx = cx + (R + 30) * math.cos(a); by = cy - (R + 30) * math.sin(a)
    c.save(); c.translate(bx, by); c.rotate(-a); c.rectangle(-14, -13, 32, 26); c.fill(); c.restore()
bz = cairo.RadialGradient(cx - 60, cy - 80, 30, cx, cy, R + 34)
bz.add_color_stop_rgb(0, 0.62, 0.64, 0.67); bz.add_color_stop_rgb(1, 0.25, 0.26, 0.29)
c.set_source(bz); c.arc(cx, cy, R + 31, 0, 2 * math.pi); c.fill()
c.set_source_rgb(0.05, 0.05, 0.06); c.arc(cx, cy, R + 8, 0, 2 * math.pi); c.fill()

# Screen: BreatheFree's white data screen
c.save(); c.arc(cx, cy, R, 0, 2 * math.pi); c.clip()
c.set_source_rgb(1, 1, 1); c.paint()
sc = 2 * R / 280.0
sx = lambda v: cx - R + v * sc
sy = lambda v: cy - R + v * sc
c.set_source_rgb(0.75, 0.42, 0.24); c.set_line_width(2 * sc)
for y in (99.5, 180.5):
    c.move_to(sx(0), sy(y)); c.line_to(sx(280), sy(y)); c.stroke()
c.move_to(sx(140), sy(99.5)); c.line_to(sx(140), sy(180.5)); c.stroke()
text("RESP. RATE", sx(140), sy(33), 11 * sc)
text("6", sx(140), sy(68), 46 * sc)
text("TIMER", sx(72), sy(116), 10.5 * sc); text("12:30", sx(72), sy(148), 33 * sc)
text("STRESS", sx(210), sy(116), 10.5 * sc); text("14", sx(210), sy(148), 33 * sc)
text("HEART RATE", sx(140), sy(190), 11 * sc); text("58", sx(140), sy(236), 60 * sc)
c.restore()
hl = cairo.LinearGradient(cx, cy - R, cx, cy)
hl.add_color_stop_rgba(0, 1, 1, 1, 0.10); hl.add_color_stop_rgba(1, 1, 1, 1, 0)
c.set_source(hl); c.arc(cx, cy, R, math.pi, 2 * math.pi); c.fill()

# Text on the left
left = 110
text("BreatheFree", left, 205, 96, anchor="l", rgb=(1, 1, 1))
text("Free-form breathwork & IMT recording", left, 285, 34, bold=False, anchor="l", rgb=(0.80, 0.95, 0.97))
bullets = [
    "Breathe on your own or follow any protocol",
    "Live respiration rate, heart rate and stress",
    "Laps, summary and Garmin Connect charts",
]
for i, b in enumerate(bullets):
    y = 372 + 58 * i
    c.set_source_rgb(0.45, 0.90, 0.95); c.arc(left + 10, y, 7, 0, 2 * math.pi); c.fill()
    text(b, left + 36, y, 28, bold=False, anchor="l", rgb=(1, 1, 1))

s.write_to_png("art/store_hero_1440x720.png")
