#!/usr/bin/env python3
"""Render the two 128 x 128 "icons for App Store on device" (the icons the
Connect IQ Store app shows on the watch itself):

  art/store_device_icon_64color.png  - only the 64 colors of 64-color
                                       watches (each channel 00/55/AA/FF),
                                       no partial transparency
  art/store_device_icon_24bit.png    - full color, antialiased

Same design as the launcher icon (art/launcher_icon.png), redrawn as
vectors so the edges stay clean at this size. Run from the project root;
needs cairocffi and Pillow.
"""
import math, cairocffi as cairo
from PIL import Image

N = 128
BLUE = (18, 120, 170)  # launcher icon blue

# (center y, amplitude, line width) in 320 px launcher-icon units
WAVES = [(93, 27, 22), (160, 16, 17), (220, 10, 12)]
X0, X1 = 48, 272


def render(scale_px):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, scale_px, scale_px)
    c = cairo.Context(s)
    c.scale(scale_px / 320.0, scale_px / 320.0)
    c.set_source_rgb(*[v / 255 for v in BLUE])
    c.arc(160, 160, 158, 0, 2 * math.pi)
    c.fill()
    c.set_source_rgb(1, 1, 1)
    c.set_line_cap(cairo.LINE_CAP_BUTT)
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    for yc, amp, lw in WAVES:
        c.set_line_width(lw)
        for i in range(0, 101):
            x = X0 + (X1 - X0) * i / 100
            y = yc - amp * math.sin(2 * math.pi * i / 100)
            (c.move_to if i == 0 else c.line_to)(x, y)
        c.stroke()
    s.flush()
    return Image.frombuffer("RGBA", (scale_px, scale_px), bytes(s.get_data()),
                            "raw", "BGRa", 0, 1)


full = render(N)
full.save("art/store_device_icon_24bit.png")

# 64-color version: composite antialiased edges over black (the watch's
# store background), keep pixels fully opaque or fully transparent, and
# snap every channel to 00/55/AA/FF.
LEVELS = (0x00, 0x55, 0xAA, 0xFF)
snap = lambda v: min(LEVELS, key=lambda l: abs(l - v))
out = Image.new("RGBA", (N, N))
px, op = full.load(), out.load()
for y in range(N):
    for x in range(N):
        r, g, b, a = px[x, y]
        if a < 128:
            op[x, y] = (0, 0, 0, 0)
        else:
            # cairo data is premultiplied: dividing by 255 composites over black
            op[x, y] = (snap(r), snap(g), snap(b), 255)
out.save("art/store_device_icon_64color.png")
