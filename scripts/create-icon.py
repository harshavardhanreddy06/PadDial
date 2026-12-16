#!/usr/bin/env python3
"""Regenerate the original PadDial icon and Apple iconset. Requires Pillow only."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
import math
ROOT = Path(__file__).resolve().parent.parent
out = ROOT / "Resources" / "AppIcon.iconset"
out.mkdir(parents=True, exist_ok=True)
N = 1024
base = Image.new("RGBA", (N, N))
shadow = Image.new("RGBA", (N, N))
ImageDraw.Draw(shadow).rounded_rectangle((86, 102, 938, 954), radius=190, fill=(4, 12, 28, 150))
base.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(26)))
mask = Image.new("L", (N, N))
ImageDraw.Draw(mask).rounded_rectangle((78, 68, 946, 936), radius=194, fill=255)
gradient = Image.new("RGBA", (N, N))
pixels = gradient.load()
for y in range(N):
    for x in range(N):
        t = min(1, max(0, (y - 68) / 868))
        glow = max(0, 1 - math.hypot((x-220)/850, (y-160)/850))
        pixels[x,y] = (int(23-9*t+13*glow), int(46-24*t+20*glow), int(66-19*t+22*glow), 255)
gradient.putalpha(mask)
base.alpha_composite(gradient)
draw = ImageDraw.Draw(base)
draw.rounded_rectangle((79,69,945,935), radius=193, outline=(53,80,98,255), width=3)
# Trackpad shape: graphite surface, softly lit rim.
padshadow=Image.new("RGBA",(N,N))
ImageDraw.Draw(padshadow).rounded_rectangle((180, 250, 844, 802), radius=98, fill=(0,0,0,180))
base.alpha_composite(padshadow.filter(ImageFilter.GaussianBlur(19)))
padmask = Image.new("L",(N,N))
ImageDraw.Draw(padmask).rounded_rectangle((174, 221, 850, 781), radius=96, fill=255)
pad = Image.new("RGBA",(N,N))
pp=pad.load()
for y in range(N):
    for x in range(N):
        t=min(1,max(0,(y-221)/560))
        pp[x,y]=(int(53-23*t),int(75-28*t),int(91-30*t),255)
pad.putalpha(padmask); base.alpha_composite(pad)
draw=ImageDraw.Draw(base)
draw.rounded_rectangle((174,221,850,781),radius=96,outline=(135,164,177,255),width=5)
# Four edge rails. Bright teal sides, subdued top and bottom.
draw.rounded_rectangle((206,322,251,680),radius=22,fill=(56,217,209,255))
draw.rounded_rectangle((773,322,818,680),radius=22,fill=(56,217,209,255))
draw.rounded_rectangle((324,252,700,279),radius=13,fill=(96,147,163,255))
draw.rounded_rectangle((324,723,700,750),radius=13,fill=(96,147,163,255))
# Central dial: partial arc plus position indicator, rather than text or a logo.
draw.arc((374,363,650,639),start=144,end=396,fill=(116,148,162,255),width=17)
draw.arc((374,363,650,639),start=205,end=314,fill=(119,242,230,255),width=17)
draw.ellipse((486,475,538,527),fill=(119,242,230,255))
draw.line((512,501,579,430),fill=(119,242,230,255),width=13)
draw.ellipse((572,423,586,437),fill=(119,242,230,255))
# Original transparent PNG plus all standard .iconset sizes.
base.save(ROOT / "Resources" / "PadDialIcon.png")
for s in (16,32,128,256,512):
    base.resize((s,s),Image.Resampling.LANCZOS).save(out/f"icon_{s}x{s}.png")
    base.resize((s*2,s*2),Image.Resampling.LANCZOS).save(out/f"icon_{s}x{s}@2x.png")
