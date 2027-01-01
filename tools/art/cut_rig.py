"""도트 그림 한 장을 마디(몸·머리·팔·꼬리)로 잘라 Resources/Unit/<id>_<마디>.png로 저장한다.

  python3 tools/art/cut_rig.py
"""
from PIL import Image

# 마디마다 (x, y) -> 그 마디에 속하는가. 좌표는 64x64 그림의 점 단위
RIGS = {
    "gamtu": {
        "arm_l": lambda x, y: x <= 25 and 39 <= y <= 49,
        "arm_r": lambda x, y: x >= 37 and 39 <= y <= 49,
        "head": lambda x, y: y <= 38,
    },
    "baekho": {
        "arm_l": lambda x, y: x <= 23 and 43 <= y <= 51,
        "arm_r": lambda x, y: 35 <= x <= 40 and 43 <= y <= 51,
        "tail": lambda x, y: x >= 41 and 44 <= y <= 50,
        "head": lambda x, y: y <= 37 or (y <= 42 and (x <= 23 or x >= 35)),
    },
    "jujak": {
        # 쇠뇌와 앞손. 반동으로 함께 밀린다
        "bow": lambda x, y: (x <= 25 and 36 <= y <= 51) or (x <= 27 and 36 <= y <= 44),
        "head": lambda x, y: y <= 35 or (y <= 37 and x >= 38),
    },
}
OUTLINE = (22, 8, 12, 255)
# 관절이 벌어지지 않게 몸의 점을 팔 마디에도 겹쳐 담는다: (x0, y0, x1, y1), 끝 포함
OVERLAP = {
    "gamtu": {"arm_l": (26, 39, 28, 43), "arm_r": (34, 39, 36, 43)},
    "baekho": {"arm_l": (24, 42, 26, 46), "arm_r": (32, 42, 34, 46)},
    "jujak": {"bow": (28, 40, 33, 45)},
}
# 가려져 있던 부분을 그려 넣는다: (x0, y0, x1, y1, 색)
PAINT = {"baekho": {"tail": [(34, 46, 40, 46, OUTLINE), (34, 47, 41, 47, (238, 233, 232, 255)), (34, 48, 40, 48, OUTLINE)]}}

for unit, parts in RIGS.items():
    src = Image.open(f"Resources/Unit/{unit}.png").convert("RGBA")
    layers = {name: Image.new("RGBA", src.size) for name in ["body", *parts]}
    taken = {}
    for y in range(src.height):
        for x in range(src.width):
            if src.getpixel((x, y))[3] == 0:
                continue
            name = next((n for n, inside in parts.items() if inside(x, y)), "body")
            taken[x, y] = name
            layers[name].putpixel((x, y), src.getpixel((x, y)))
    for (x, y), name in taken.items():
        near = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
        if name == "head" and any(taken.get(p) == "body" for p in [(x, y + 1), (x, y + 2)]):
            layers["body"].putpixel((x, y), src.getpixel((x, y)))  # 고개를 숙여도 목이 비지 않게
        elif name not in ("body", "head") and any(taken.get(p) == "body" for p in near):
            layers["body"].putpixel((x, y), OUTLINE)  # 팔을 들어도 몸의 외곽선이 남게
    for name, (x0, y0, x1, y1) in OVERLAP.get(unit, {}).items():
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if src.getpixel((x, y))[3]:
                    layers[name].putpixel((x, y), src.getpixel((x, y)))
    for name, strokes in PAINT.get(unit, {}).items():
        for x0, y0, x1, y1, color in strokes:
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    if layers[name].getpixel((x, y))[3] == 0:
                        layers[name].putpixel((x, y), color)
    for name, image in layers.items():
        image.save(f"Resources/Unit/{unit}_{name}.png")
