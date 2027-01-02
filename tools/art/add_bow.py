"""화랑의 활과 활을 든 팔(hwarang_bow.png)을 찍고, 몸과 겹쳐 hwarang.png를 만든다.

받은 그림의 활은 선이 가늘어 그대로 줄이면 끊긴다. 모양과 색을 따라 다시 찍는다.

  python3 tools/art/add_bow.py
"""
from PIL import Image, ImageDraw

OUTLINE = (12, 8, 10, 255)
WOOD, WOOD_LIGHT = (104, 52, 30, 255), (150, 86, 44, 255)
GOLD, RED, RED_DARK = (232, 170, 50, 255), (196, 40, 58, 255), (130, 24, 44, 255)
STRING, SKIN, SKIN_SHADE = (190, 170, 130, 255), (250, 214, 196, 255), (236, 150, 140, 255)

body = Image.open("Resources/Unit/hwarang_body.png").convert("RGBA")
bow = Image.new("RGBA", (64, 64))
d = ImageDraw.Draw(bow)
# 활대: 위 끝 - 위 배 - 손잡이 - 아래 배 - 아래 끝
limb = [(16, 27), (15, 30), (14, 34), (15, 37), (17, 40), (17, 43), (17, 47), (19, 49), (22, 52)]
d.line(limb, fill=WOOD, width=2)
d.line(limb[:3], fill=WOOD_LIGHT, width=1)
d.line(limb[5:8], fill=WOOD_LIGHT, width=1)
for x, y in [(15, 29), (14, 35), (15, 36), (17, 46), (21, 51), (22, 51)]:
    d.point((x, y), fill=GOLD)
d.line([(13, 29), (14, 28)], fill=RED)  # 위 끝의 붉은 매듭
d.line([(16, 25), (16, 26)], fill=RED_DARK)
d.line([(19, 53), (21, 52)], fill=RED)  # 아래 끝의 붉은 매듭
d.point((18, 53), fill=RED_DARK)
# 외곽선(줄과 팔은 나중에 얹는다)
solid = {(x, y) for y in range(64) for x in range(64) if bow.getpixel((x, y))[3]}
for x, y in solid:
    for p in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]:
        if p not in solid and body.getpixel(p)[3] == 0:
            bow.putpixel(p, OUTLINE)
d.line([(17, 27), (23, 51)], fill=STRING)
# 뻗은 팔과 활을 쥔 손
d.rectangle([19, 39, 24, 42], fill=RED, outline=OUTLINE)
d.line([(22, 40), (22, 41)], fill=RED_DARK)
d.rectangle([16, 39, 19, 42], fill=SKIN, outline=OUTLINE)
d.point((17, 41), fill=SKIN_SHADE)
d.point((18, 40), fill=SKIN_SHADE)
bow.save("Resources/Unit/hwarang_bow.png")
whole = body.copy()
whole.alpha_composite(bow)
whole.save("Resources/Unit/hwarang.png")
