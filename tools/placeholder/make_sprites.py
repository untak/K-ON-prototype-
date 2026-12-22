"""임시 캐릭터 도트 생성기 (정식 도트가 나오면 같은 이름의 PNG로 덮어쓰면 된다).

48x48 / 64x64(전설), 2~2.5등신, 외곽선 1px. 부위(귀·뿔·모자·꼬리)를 조합해 실루엣만 구분되게 한다.
사용: pip install pillow && python tools/placeholder/make_sprites.py
"""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2] / "Resources"
INK = (22, 18, 32, 255)


def c(h, k=1.0):
    h = h.lstrip("#")
    return tuple(min(255, int(int(h[i:i + 2], 16) * k)) for i in (0, 2, 4)) + (255,)


def outline(im):
    src, out = im.load(), im.copy()
    dst = out.load()
    for y in range(im.height):
        for x in range(im.width):
            if src[x, y][3] == 0 and any(0 <= x + a < im.width and 0 <= y + b < im.height and src[x + a, y + b][3]
                                         for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                dst[x, y] = INK
    return out


def unit(name, body, hair, skin="#f4d3b0", eye="#2a2038", parts=(), accent="#ffd84a", size=48):
    im = Image.new("RGBA", (48, 48))
    d = ImageDraw.Draw(im)
    H, B, S, A = c(hair), c(body), c(skin), c(accent)
    if "tail" in parts:
        d.polygon([(33, 40), (44, 34), (45, 24), (40, 28), (31, 36)], fill=H); d.polygon([(45, 24), (40, 28), (44, 31)], fill=c("#ffffff"))
    if "tails" in parts:
        for tx, ty in ((4, 18), (2, 28), (44, 18), (46, 28), (9, 10), (39, 10)):
            d.line([(24, 38), (tx, ty)], fill=H, width=5); d.ellipse([tx - 3, ty - 3, tx + 2, ty + 2], fill=c("#ffffff"))
    if "wings" in parts:
        for s in (1, -1):
            for i in range(4):
                d.line([(24 + s * 6, 32), (24 + s * (20 - i * 2), 17 + i * 6)], fill=c(accent, 1 - i * .13), width=4)
    if "shell" in parts:
        d.ellipse([8, 24, 40, 45], fill=A); d.ellipse([12, 27, 36, 43], fill=c(accent, .72))
    if "longhair" in parts:
        d.rounded_rectangle([12, 14, 36, 41], 6, fill=H)
    # 몸통 · 팔 · 다리
    d.rectangle([19, 40, 22, 45], fill=c(body, .55)); d.rectangle([26, 40, 29, 45], fill=c(body, .55))
    d.polygon([(19, 30), (29, 30), (33, 42), (15, 42)], fill=B); d.polygon([(26, 30), (29, 30), (33, 42), (28, 42)], fill=c(body, .74))
    d.rectangle([14, 32, 17, 38], fill=c(body, .86)); d.rectangle([31, 32, 34, 38], fill=c(body, .7))
    d.rectangle([14, 38, 17, 40], fill=S); d.rectangle([31, 38, 34, 40], fill=S)
    d.line([(17, 36), (31, 36)], fill=A)
    # 뿔 · 귀 (머리 뒤)
    if "ears" in parts:
        for s in (1, -1):
            d.polygon([(24 + s * 5, 12), (24 + s * 12, 15), (24 + s * 12, 2)], fill=H); d.polygon([(24 + s * 8, 11), (24 + s * 11, 12), (24 + s * 11, 6)], fill=c("#ffb4b4"))
    if "roundears" in parts:
        for s in (1, -1):
            d.ellipse([24 + s * 10 - 4, 5, 24 + s * 10 + 4, 13], fill=H)
    if "antlers" in parts:
        for s in (1, -1):
            d.line([(24 + s * 6, 10), (24 + s * 10, 1)], fill=A, width=2); d.line([(24 + s * 8, 5), (24 + s * 14, 3)], fill=A, width=2)
    # 머리
    d.ellipse([12, 9, 36, 31], fill=H); d.ellipse([14, 14, 34, 31], fill=S)
    d.pieslice([12, 8, 36, 27], 180, 360, fill=H)
    for x, w in ((15, 5), (21, 4), (27, 5)):
        d.polygon([(x, 16), (x + w, 16), (x + w // 2, 21)], fill=H)
    d.arc([15, 10, 31, 22], 200, 260, fill=c(hair, 1.5))
    if "oneeye" in parts:
        d.ellipse([20, 20, 28, 27], fill=c("#ffffff")); d.rectangle([23, 22, 25, 25], fill=c(eye))
    else:
        for x in (18, 28):
            d.rectangle([x, 21, x + 2, 25], fill=c(eye)); d.point((x, 21), fill=c("#ffffff"))
    d.point((23, 28), fill=c("#a04848")); d.point((24, 28), fill=c("#a04848"))
    d.point((16, 26), fill=c("#ee9a8a")); d.point((32, 26), fill=c("#ee9a8a"))
    # 앞 장식
    if "horn" in parts:
        d.polygon([(22, 11), (26, 11), (24, 2)], fill=A)
    if "horns" in parts:
        for s in (1, -1):
            d.polygon([(24 + s * 5, 11), (24 + s * 9, 13), (24 + s * 11, 3)], fill=A)
    if "gat" in parts:  # 갓
        d.rectangle([18, 2, 30, 10], fill=c("#26222e")); d.ellipse([8, 8, 40, 14], fill=c("#26222e")); d.line([(18, 8), (30, 8)], fill=A)
    if "club" in parts:
        d.line([(35, 40), (42, 22)], fill=c("#7a4a26"), width=5); [d.point((x, y), fill=A) for x, y in ((41, 24), (39, 28), (42, 28), (38, 33))]
    if "lantern" in parts:
        d.line([(33, 34), (40, 30)], fill=c("#7a4a26")); d.ellipse([36, 30, 45, 41], fill=A); d.ellipse([38, 32, 42, 38], fill=c("#ffffff"))
    if "beak" in parts:
        d.polygon([(22, 26), (27, 26), (24, 31)], fill=A)
    if "stripes" in parts:
        for y in (32, 36, 40):
            d.line([(16, y), (20, y)], fill=INK); d.line([(28, y), (32, y)], fill=INK)
        d.line([(24, 9), (24, 14)], fill=INK); d.line([(20, 10), (21, 14)], fill=INK); d.line([(28, 10), (27, 14)], fill=INK)
    if "teeth" in parts:
        d.rectangle([19, 27, 29, 29], fill=c("#ffffff")); [d.point((x, 28), fill=INK) for x in (21, 24, 27)]
    im = outline(im)
    if size == 64:  # 전설: 64칸 캔버스에 1.33배
        im = im.resize((64, 64), Image.NEAREST)
    im.save(ROOT / "Unit" / f"{name}.png")


def ghost(name, col, size=32, parts=()):
    im = Image.new("RGBA", (size, size))
    d = ImageDraw.Draw(im)
    k = size / 32
    r = lambda *v: [int(x * k) for x in v]
    d.ellipse(r(5, 3, 26, 25), fill=c(col)); d.rectangle(r(5, 14, 26, 25), fill=c(col))
    for i in range(4):
        d.polygon([tuple(r(5 + i * 5.3, 24)), tuple(r(10.3 + i * 5.3, 24)), tuple(r(7.6 + i * 5.3, 30))], fill=c(col))
    d.pieslice(r(5, 3, 26, 25), 300, 60, fill=c(col, .72)); d.rectangle(r(21, 14, 26, 25), fill=c(col, .72))
    if "mask" in parts:
        d.ellipse(r(8, 7, 23, 22), fill=c("#f2e6cc")); d.line(r(10, 9, 14, 11), fill=c("#b02a2a"), width=max(1, int(k))); d.line(r(21, 9, 17, 11), fill=c("#b02a2a"), width=max(1, int(k)))
    if "horns" in parts:
        for s in (1, -1):
            d.polygon([tuple(r(16 + s * 5, 6)), tuple(r(16 + s * 9, 9)), tuple(r(16 + s * 12, 0))], fill=c("#ffd84a"))
    if "armor" in parts:
        d.rectangle(r(5, 17, 26, 23), fill=c("#7e8696")); d.line(r(5, 20, 26, 20), fill=c("#4a5060"), width=max(1, int(k))); d.rectangle(r(12, 1, 19, 5), fill=c("#7e8696"))
    if "runner" in parts:
        d.polygon([tuple(r(6, 8)), tuple(r(0, 3)), tuple(r(9, 5))], fill=c(col, .8))
    for x in (11, 18):
        d.rectangle(r(x, 11, x + 2, 15), fill=c("#ff5a4a") if "boss" in parts else INK)
        d.rectangle(r(x, 11, x + .6, 12), fill=c("#ffffff"))
    if "boss" in parts:
        d.rectangle(r(11, 18, 20, 20), fill=INK); [d.rectangle(r(x, 18, x + 1, 19), fill=c("#ffffff")) for x in (12, 15, 18)]
    outline(im).save(ROOT / "Enemy" / f"{name}.png")


def main():
    (ROOT / "Unit").mkdir(parents=True, exist_ok=True); (ROOT / "Enemy").mkdir(parents=True, exist_ok=True)
    unit("dokkaebi", "#c8542a", "#7a3a1c", "#e88a5a", parts=("horn", "club"))
    unit("lantern_dokkaebi", "#3a7a5a", "#2a4a3c", "#8ad0a0", parts=("horn", "lantern"), accent="#ffb52e")
    unit("duoksini", "#4a2a7a", "#2a1a44", "#a880d0", parts=("horns", "club", "teeth"), accent="#e0b0ff")
    unit("white_fox", "#4ab0c0", "#eef4ff", parts=("ears", "tail"))
    unit("samjogo", "#2a2430", "#1e1a28", "#4a4258", eye="#ffb02e", parts=("wings", "beak"), accent="#ff8a2a")
    unit("gumiho", "#d0407a", "#fff0e0", eye="#c02860", parts=("ears", "tails", "longhair"), accent="#ffd84a", size=64)
    unit("water_ghost", "#2a6a9a", "#16324a", "#a8d8e0", parts=("longhair",), accent="#78ccf4")
    unit("maiden_ghost", "#eceaf6", "#15121e", "#e8e4f0", eye="#a02838", parts=("longhair",), accent="#c02838")
    unit("eoduksini", "#1c1826", "#0e0c16", "#3c3450", eye="#c090ff", parts=("oneeye", "longhair"), accent="#8a5ae0")
    unit("jangseung", "#8a5a30", "#5a3a1e", "#c8945a", parts=("gat", "teeth"), accent="#d43a2a")
    unit("haetae", "#2a8ac0", "#1c5a96", "#8ad0f0", parts=("horn", "roundears", "teeth"), accent="#ffe066")
    unit("bulgasari", "#6a6e7e", "#4a4c5a", "#a4a8b8", parts=("horns", "roundears", "shell"), accent="#c08a4a")
    unit("baekho", "#f0f2fa", "#ffffff", "#f6f0f0", eye="#2a70c0", parts=("roundears", "stripes", "tail"), accent="#7ea0c8")
    unit("hyeonmu", "#2a5a5a", "#1c3c48", "#a0d0c8", parts=("shell", "gat"), accent="#3a94a8")
    unit("cheongryong", "#2a60d0", "#3a9ae8", "#d8f0ff", eye="#e0a020", parts=("antlers", "longhair", "tail"), accent="#ffd84a", size=64)
    unit("jujak", "#d83020", "#ff7a2a", "#ffe0c0", eye="#b02010", parts=("wings", "horn"), accent="#ffb52e", size=64)
    ghost("japgwi", "#c9bfe0")
    ghost("yagwang", "#8ee0b8", parts=("runner",))
    ghost("changgwi", "#d8a4a4", parts=("armor",))
    ghost("elite", "#e0b070", 48, ("mask", "horns"))
    ghost("boss", "#7a5ac0", 64, ("horns", "boss"))


main()
