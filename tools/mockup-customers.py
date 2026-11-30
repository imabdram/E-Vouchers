"""Rough preview: a Customers screen built from the sale messages.

Not app code and nothing is built -- a layout drawing for approval.

Customers come from "You sell $+0.50 of airtime to 717964546 on 29-11-2026 ..."
messages, which the app already parses into Sale records.
"""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(HERE, "..", "docs", "screens")

W, H = 390, 820

BG = (244, 245, 247)
WHITE = (255, 255, 255)
INK = (15, 27, 42)
INK_SOFT = (36, 52, 71)
MUTED = (115, 128, 143)
LINE = (231, 234, 239)
RED = (225, 25, 41)
RED_DARK = (156, 18, 32)
RED_SOFT = (253, 232, 234)
GREEN = (14, 138, 98)
GREEN_SOFT = (227, 244, 236)
GOLD = (181, 122, 20)
GOLD_SOFT = (251, 241, 217)


def font(size, bold=False):
    for name in (("segoeuib.ttf" if bold else "segoeui.ttf"),
                 ("arialbd.ttf" if bold else "arial.ttf")):
        path = os.path.join(r"C:\Windows\Fonts", name)
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                pass
    return ImageFont.load_default()


F_LABEL = font(8, True)
F_TINY = font(8)
F_SMALL = font(9)
F_BODY = font(10)
F_ROW = font(11)
F_H = font(15, True)
F_TITLE = font(24, True)
F_BIG = font(22, True)
F_MONEY = font(12, True)


def text(d, xy, s, f, fill=INK, anchor="la"):
    d.text(xy, s, font=f, fill=fill, anchor=anchor)


def rrect(d, box, r, fill=None, outline=None, width=1):
    d.rounded_rectangle(box, radius=r, fill=fill, outline=outline, width=width)


def icon(d, name, cx, cy, size=15, color=INK, width=2):
    s = size / 2.0
    width = max(1, int(round(width)))
    def ib(box):
        return tuple(int(round(v)) for v in box)
    if name == "search":
        r = s * 0.6
        d.ellipse(ib((cx - r - 1, cy - r - 1, cx + r - 1, cy + r - 1)), outline=color, width=width)
        d.line((cx + r - 2, cy + r - 2, cx + s, cy + s), fill=color, width=width)
    elif name == "chart":
        for i, h in enumerate((0.45, 0.85, 0.65)):
            x = cx - s * 0.75 + i * s * 0.7
            rrect(d, (x, cy + s * 0.8 - h * size, x + s * 0.42, cy + s * 0.8), 1.5, fill=color)
    elif name == "home":
        d.polygon([(int(cx), int(cy - s)), (int(cx - s), int(cy - s * 0.1)),
                   (int(cx + s), int(cy - s * 0.1))], fill=color)
        d.rectangle((int(cx - s * 0.7), int(cy - s * 0.1), int(cx + s * 0.7), int(cy + s * 0.75)),
                    outline=color, width=width)
    elif name == "cal":
        rrect(d, ib((cx - s, cy - s * 0.7, cx + s, cy + s)), 3, outline=color, width=width)
        d.line((cx - s, cy - s * 0.2, cx + s, cy - s * 0.2), fill=color, width=width)
    elif name == "insights":
        d.line((cx - s, cy + s * 0.8, cx + s, cy + s * 0.8), fill=color, width=width)
        d.line((cx - s * 0.6, cy + s * 0.4, cx - s * 0.1, cy - s * 0.2), fill=color, width=width)
        d.line((cx - s * 0.1, cy - s * 0.2, cx + s * 0.3, cy + s * 0.1), fill=color, width=width)
        d.line((cx + s * 0.3, cy + s * 0.1, cx + s * 0.7, cy - s * 0.5), fill=color, width=width)
    elif name == "people":
        d.ellipse(ib((cx - s * 0.9, cy - s * 0.9, cx - s * 0.1, cy - s * 0.1)), outline=color, width=width)
        d.ellipse(ib((cx + s * 0.1, cy - s * 0.9, cx + s * 0.9, cy - s * 0.1)), outline=color, width=width)
        d.arc((cx - s, cy - s * 0.1, cx + s, cy + s), 180, 360, fill=color, width=width)


def status(d):
    text(d, (20, 10), "9:41", F_TINY, MUTED)
    rrect(d, (W - 34, 12, W - 22, 18), 2, outline=MUTED)
    for i in range(3):
        d.line((W - 58 + i * 4, 18 - i * 3, W - 58 + i * 4, 18), fill=MUTED, width=2)


def header(d, eyebrow, title, sub, action=None):
    text(d, (20, 38), eyebrow.upper(), F_LABEL, MUTED)
    text(d, (20, 52), title, F_TITLE, INK)
    text(d, (20, 88), sub, F_SMALL, MUTED)
    if action:
        rrect(d, (W - 62, 40, W - 20, 82), 13, fill=WHITE, outline=LINE)
        icon(d, action, W - 41, 61, 16, INK, 1.8)


def bottom_nav(d, active):
    top = H - 64
    d.rectangle((0, top, W, H), fill=WHITE)
    d.line((0, top, W, top), fill=LINE)
    items = [("home", "Home"), ("cal", "Daily"), ("insights", "Monthly"), ("people", "Customers")]
    slot = W / len(items)
    for i, (glyph, name) in enumerate(items):
        cx = slot * i + slot / 2
        if i == active:
            rrect(d, (cx - 26, top + 9, cx + 26, top + 33), 12, fill=RED_SOFT)
            color = RED
        else:
            color = MUTED
        icon(d, glyph, cx, top + 21, 15, color, 1.8)
        text(d, (cx, top + 41), name, F_TINY, color, anchor="ma")


# ------------------------------------------------------------------ screen
def screen_customers():
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    status(d)
    header(d, "Customers", "Your customers", "Built from the sale messages you sent")

    # ------------------------------------------------- sales at the top
    half = (W - 48) / 2
    cards = [
        ("SALES TODAY", "$86.50", "14 sales", RED, RED_SOFT),
        ("SALES THIS MONTH", "$1,204.00", "187 sales", GREEN, GREEN_SOFT),
    ]
    for i, (cap, val, sub, color, soft) in enumerate(cards):
        x = 16 + i * (half + 16)
        rrect(d, (x, 104, x + half, 216), 16, fill=WHITE, outline=LINE)
        rrect(d, (x + 12, 116, x + 40, 144), 9, fill=soft)
        icon(d, "chart", x + 26, 130, 12, color, 2)
        text(d, (x + 12, 154), cap, F_LABEL, MUTED)
        text(d, (x + 12, 168), val, F_BIG, color)
        text(d, (x + 12, 198), sub, F_TINY, MUTED)

    # ------------------------------------------------- rank chips
    text(d, (20, 232), "RANK BY", F_LABEL, MUTED)
    x = 80
    for name, active in (("Money", True), ("Visits", False)):
        wch = 7 * len(name) + 26
        rrect(d, (x, 226, x + wch, 252), 12, fill=INK if active else WHITE,
              outline=None if active else LINE)
        text(d, (x + wch / 2, 233), name, F_SMALL, WHITE if active else MUTED, anchor="ma")
        x += wch + 7

    # ------------------------------------------------- two spotlights
    spotlight_y = 264
    for i, (cap, name, value, sub, color, soft) in enumerate([
        ("MOST PAID", "Abdi.karim", "$312.00", "27 sales", GOLD, GOLD_SOFT),
        ("MOST FREQUENT", "Hodan.ali", "41 sales", "$268.50", RED, RED_SOFT),
    ]):
        x = 16 + i * (half + 16)
        rrect(d, (x, spotlight_y, x + half, spotlight_y + 74), 14, fill=soft)
        text(d, (x + 12, spotlight_y + 10), cap, F_LABEL, color)
        text(d, (x + 12, spotlight_y + 26), name, F_ROW, INK)
        text(d, (x + 12, spotlight_y + 44), value, F_MONEY, INK)
        text(d, (x + 12, spotlight_y + 60), sub, F_TINY, MUTED)

    # ------------------------------------------------- ranking list
    y = 352
    text(d, (20, y), "All customers this month", F_H, INK)
    text(d, (W - 20, y + 4), "by amount", F_TINY, MUTED, anchor="ra")
    y += 22

    rows = [
        ("AK", "Abdi.karim", "252611111111", "27 sales", "$312.00", 1.0),
        ("HA", "Hodan.ali", "252610000001", "41 sales", "$268.50", 0.86),
        ("FA", "Fatima", "252633333333", "19 sales", "$190.00", 0.61),
        ("YA", "Yusuf.ali", "252622222222", "12 sales", "$96.00", 0.31),
        ("MO", "Mohamed", "252644444444", "8 sales", "$54.50", 0.17),
    ]
    for initials, name, number, count, amount, share in rows:
        rrect(d, (16, y, W - 16, y + 58), 13, fill=WHITE, outline=LINE)
        d.ellipse((28, y + 12, 62, y + 46), fill=RED_SOFT)
        text(d, (45, y + 22), initials, F_TINY, RED, anchor="ma")
        text(d, (72, y + 10), name, F_ROW, INK)
        text(d, (72, y + 26), number, F_TINY, MUTED)
        text(d, (W - 30, y + 10), amount, F_MONEY, INK, anchor="ra")
        text(d, (W - 30, y + 26), count, F_TINY, MUTED, anchor="ra")
        rrect(d, (72, y + 44, W - 30, y + 48), 2, fill=LINE)
        rrect(d, (72, y + 44, 72 + (W - 102) * share, y + 48), 2, fill=RED)
        y += 64

    text(d, (W / 2, y + 4), "Tap a customer to see every sale", F_TINY, MUTED, anchor="ma")

    bottom_nav(d, 3)
    return img


def frame(img, label):
    m = 8
    tile = Image.new("RGB", (W + m * 2, H + m * 2 + 26), BG)
    d = ImageDraw.Draw(tile)
    rrect(d, (m, m + 3, m + W, m + H + 3), 26, fill=(224, 228, 234))
    mask = Image.new("L", (W, H), 0)
    md = ImageDraw.Draw(mask)
    rrect(md, (0, 0, W - 1, H - 1), 24, fill=255)
    tile.paste(img, (m, m), mask)
    d = ImageDraw.Draw(tile)
    rrect(d, (m, m, m + W, m + H), 24, outline=(209, 215, 223), width=2)
    rrect(d, (m + W / 2 - 32, m + 7, m + W / 2 + 32, m + 16), 4, fill=(226, 231, 237))
    text(d, (m + W / 2, m + H + 7), label, F_SMALL, MUTED, anchor="ma")
    return tile


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    out = os.path.join(OUT_DIR, "customers-preview.png")
    img = screen_customers()
    img.save(out)
    frame(img, "Customers").save(os.path.join(OUT_DIR, "customers-frame.png"))
    print(out)


if __name__ == "__main__":
    main()





