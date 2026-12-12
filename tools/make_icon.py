#!/usr/bin/env python3
"""Render icon.png (512) and TankAggroDisplay/icon.tga (256) from the
vector design in icon.svg. Circular-safe: the addon compartment masks
icons into a circle, so the design lives inside a gold ring."""
from pathlib import Path
from PIL import Image, ImageDraw

S = 4
W = 512 * S
root = Path(__file__).resolve().parent.parent

def c(hexstr, a=255):
    h = hexstr.lstrip("#")
    return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (a,)

img = Image.new("RGBA", (W, W), c("#14100c"))
d = ImageDraw.Draw(img, "RGBA")
d.ellipse([8*S, 8*S, 504*S, 504*S], outline=c("#c9973f"), width=12*S)

# Shield: green left half (on me), red right half (not on me)
shield = [(256, 84), (392, 128), (392, 252), (256, 428), (120, 252), (120, 128)]
shield = [(x*S, y*S) for x, y in shield]
d.polygon(shield, fill=c("#2e7d32"))
# right half overlay
right = [(256, 84), (392, 128), (392, 252), (256, 428)]
d.polygon([(x*S, y*S) for x, y in right], fill=c("#b71c1c"))
d.line(shield + [shield[0]], fill=c("#f5c542"), width=10*S, joint="curve")
d.line([(256*S, 84*S), (256*S, 428*S)], fill=c("#f5c542"), width=6*S)

# Bear paw in the middle
paw = c("#2b1a08")
d.ellipse([196*S, 248*S, 316*S, 338*S], fill=paw)
for cx, cy, rx, ry in [(176, 216, 26, 36), (226, 188, 28, 40),
                       (282, 188, 28, 40), (330, 216, 26, 36)]:
    d.ellipse([(cx-rx)*S, (cy-ry)*S, (cx+rx)*S, (cy+ry)*S], fill=paw)

img = img.resize((512, 512), Image.LANCZOS)
img.save(root / "icon.png")
img.resize((256, 256), Image.LANCZOS).save(
    root / "TankAggroDisplay" / "icon.tga", compression="tga_rle")
print("wrote icon.png and TankAggroDisplay/icon.tga")
