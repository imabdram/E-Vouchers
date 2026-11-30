"""Rough preview of the E-Vouchers app after the requested changes.

Not a screenshot and not app code: a layout drawing so the direction can be
approved before the existing Flutter app is modified.

Five screens, matching the requested navigation:
  Home | Daily report | Monthly report | History | Settings
No Customers tab. The 913 sender is shown as "You" everywhere.
"""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(HERE, "..", "docs", "screens", "preview-v2")
OUT_SHEET = os.path.join(OUT_DIR, "preview-v2.png")

W, H = 390, 820
BG = (244, 246, 248)
WHITE = (255, 255, 255)
INK = (16, 28, 43)
INK_SOFT = (35, 52, 71)
MUTED = (110, 122, 138)
LINE = (231, 235, 240)
RED = (225, 25, 41)
RED_SOFT = (253, 232, 234)
PINK = (240, 166, 171)
PINK_LIGHT = (247, 195, 199)
GREEN = (14, 138, 98)
GOLD = (181, 122, 20)
GOLD_SOFT = (251, 241, 217)
VIOLET = (91, 83, 200)
VIOLET_SOFT = (237, 236, 251)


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
F_BIG = font(37, True)
F_MONEY = font(14, True)
F_BTN = font(10, True)


def text(d, xy, s, f, fill=INK, anchor="la"):
    d.text(xy, s, font=f, fill=fill, anchor=anchor)


def rrect(d, box, r, fill=None, outline=None, width=1):
    d.rounded_rectangle(box, radius=r, fill=fill, outline=outline, width=width)


def icon(d, name, cx, cy, size=15, color=INK, width=2):
    s = size / 2.0
    width = max(1, int(round(width)))
    def ib(box):
        return tuple(int(round(v)) for v in box)
    if name == "home":
        d.polygon([(int(cx), int(cy - s)), (int(cx - s), int(cy - s * 0.1)),
                   (int(cx + s), int(cy - s * 0.1))], fill=color)
        d.rectangle(ib((cx - s * 0.7, cy - s * 0.1, cx + s * 0.7, cy + s * 0.75)),
                    outline=color, width=width)
    elif name == "cal":
        rrect(d, (cx - s, cy - s * 0.7, cx + s, cy + s), 3, outline=color, width=width)
        d.line((cx - s, cy - s * 0.2, cx + s, cy - s * 0.2), fill=color, width=width)
        for i in (-1, 1):
            d.line((cx + i * s * 0.45, cy - s, cx + i * s * 0.45, cy - s * 0.55), fill=color, width=width)
        for i, j in ((-0.45, 0.25), (0.15, 0.25), (-0.45, 0.65), (0.15, 0.65)):
            d.ellipse((cx + i * s - 1, cy + j * s - 1, cx + i * s + 1, cy + j * s + 1), fill=color)
    elif name == "chart":
        for i, h in enumerate((0.45, 0.85, 0.65)):
            x = cx - s * 0.75 + i * s * 0.7
            rrect(d, (x, cy + s * 0.8 - h * size, x + s * 0.42, cy + s * 0.8), 1.5, fill=color)
    elif name == "list":
        for i in (-1, 0, 1):
            y = cy + i * size / 3.3
            d.line((cx - s + 3, y, cx + s, y), fill=color, width=width)
            d.ellipse((cx - s - 1, y - 1.3, cx - s + 1.3, y + 1.3), fill=color)
    elif name == "gear":
        d.ellipse((cx - s * 0.45, cy - s * 0.45, cx + s * 0.45, cy + s * 0.45), outline=color, width=width)
        for k in range(8):
            import math
            a = k * math.pi / 4
            d.line((cx + math.cos(a) * s * 0.58, cy + math.sin(a) * s * 0.58,
                    cx + math.cos(a) * s * 0.85, cy + math.sin(a) * s * 0.85), fill=color, width=width)
    elif name == "chev_l":
        d.line((cx + s * 0.3, cy - s * 0.55, cx - s * 0.3, cy), fill=color, width=width)
        d.line((cx - s * 0.3, cy, cx + s * 0.3, cy + s * 0.55), fill=color, width=width)
    elif name == "chev_r":
        d.line((cx - s * 0.3, cy - s * 0.55, cx + s * 0.3, cy), fill=color, width=width)
        d.line((cx + s * 0.3, cy, cx - s * 0.3, cy + s * 0.55), fill=color, width=width)
    elif name == "refresh":
        d.arc((int(cx - s), int(cy - s), int(cx + s), int(cy + s)), 40, 320,
              fill=color, width=max(1, int(round(width))))
        d.polygon([(cx + s * 0.55, cy - s * 0.9), (cx + s * 1.08, cy - s * 0.45),
                   (cx + s * 0.5, cy - s * 0.3)], fill=color)
    elif name == "check":
        d.line((cx - s * 0.7, cy, cx - s * 0.1, cy + s * 0.55), fill=color, width=width)
        d.line((cx - s * 0.1, cy + s * 0.55, cx + s * 0.8, cy - s * 0.55), fill=color, width=width)
    elif name == "share":
        rrect(d, (cx - s * 0.8, cy - s * 0.2, cx + s * 0.8, cy + s * 0.9), 2, outline=color, width=width)
        d.line((cx, cy + s * 0.45, cx, cy - s * 0.9), fill=color, width=width)
        d.line((cx, cy - s * 0.9, cx - s * 0.45, cy - s * 0.45), fill=color, width=width)
        d.line((cx, cy - s * 0.9, cx + s * 0.45, cy - s * 0.45), fill=color, width=width)
    elif name == "search":
        r = s * 0.6
        d.ellipse((cx - r - 1, cy - r - 1, cx + r - 1, cy + r - 1), outline=color, width=width)
        d.line((cx + r - 2, cy + r - 2, cx + s, cy + s), fill=color, width=width)
    elif name == "clock":
        d.ellipse((cx - s, cy - s, cx + s, cy + s), outline=color, width=width)
        d.line((cx, cy, cx, cy - s * 0.55), fill=color, width=width)
        d.line((cx, cy, cx + s * 0.45, cy + s * 0.2), fill=color, width=width)
    elif name == "download":
        d.line((cx, cy - s, cx, cy + s * 0.4), fill=color, width=width)
        d.line((cx, cy + s * 0.4, cx - s * 0.45, cy - s * 0.1), fill=color, width=width)
        d.line((cx, cy + s * 0.4, cx + s * 0.45, cy - s * 0.1), fill=color, width=width)
        d.line((cx - s * 0.8, cy + s * 0.85, cx + s * 0.8, cy + s * 0.85), fill=color, width=width)
    elif name == "file":
        d.polygon([(int(cx - s * 0.8), int(cy - s)), (int(cx + s * 0.15), int(cy - s)),
                   (int(cx + s * 0.8), int(cy - s * 0.35)), (int(cx + s * 0.8), int(cy + s)),
                   (int(cx - s * 0.8), int(cy + s))], outline=color, width=width)
        d.line((cx + s * 0.15, cy - s, cx + s * 0.15, cy - s * 0.35), fill=color, width=width)
        d.line((cx + s * 0.15, cy - s * 0.35, cx + s * 0.8, cy - s * 0.35), fill=color, width=width)
        for k in (-0.1, 0.2, 0.5):
            d.line((cx - s * 0.5, cy + s * k, cx + s * 0.45, cy + s * k), fill=color, width=width)
    elif name == "upload":
        d.line((cx, cy + s, cx, cy - s * 0.4), fill=color, width=width)
        d.line((cx, cy - s * 0.4, cx - s * 0.45, cy + s * 0.1), fill=color, width=width)
        d.line((cx, cy - s * 0.4, cx + s * 0.45, cy + s * 0.1), fill=color, width=width)
        d.line((cx - s * 0.8, cy + s * 0.85, cx + s * 0.8, cy + s * 0.85), fill=color, width=width)


def status(d):
    text(d, (20, 10), "9:41", F_TINY, MUTED)
    rrect(d, (W - 34, 12, W - 22, 18), 2, outline=MUTED, width=1)
    for i in range(3):
        d.line((W - 58 + i * 4, 18 - i * 3, W - 58 + i * 4, 18), fill=MUTED, width=2)
    d.arc((W - 76, 9, W - 66, 19), 200, 340, fill=MUTED, width=1)


def header(d, eyebrow, title, sub, action=None):
    text(d, (20, 38), eyebrow.upper(), F_LABEL, MUTED)
    text(d, (20, 52), title, F_TITLE, INK)
    text(d, (20, 88), sub, F_SMALL, MUTED)
    if action:
        rrect(d, (W - 62, 40, W - 20, 82), 13, fill=WHITE, outline=LINE)
        icon(d, action, W - 41, 61, 17, INK, 1.8)


def bottom_nav(d, active):
    top = H - 64
    d.rectangle((0, top, W, H), fill=WHITE)
    d.line((0, top, W, top), fill=LINE, width=1)
    items = [("home", "Home"), ("cal", "Daily"), ("chart", "Monthly"),
             ("list", "History"), ("gear", "Settings")]
    slot = W / len(items)
    for i, (glyph, name) in enumerate(items):
        cx = slot * i + slot / 2
        if i == active:
            rrect(d, (cx - 24, top + 9, cx + 24, top + 33), 12, fill=RED_SOFT)
            color = RED
        else:
            color = MUTED
        icon(d, glyph, cx, top + 21, 15, color, 1.8)
        text(d, (cx, top + 41), name, F_TINY, color, anchor="ma")


def hero(d, img, x, y, w, h):
    card = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cd = ImageDraw.Draw(card)
    rrect(cd, (0, 0, w, h), 22, fill=(20, 33, 52, 255))
    cd.ellipse((w - 150, -80, w + 70, 140), fill=(150, 22, 38, 255))
    cd.ellipse((w - 190, 30, w + 10, 230), fill=(23, 38, 60, 255))
    img.paste(card, (x, y), card)

    rrect(d, (x + 16, y + 11, x + 90, y + 29), 9, fill=(47, 66, 91))
    text(d, (x + 22, y + 15), "THIS MONTH", F_LABEL, (208, 219, 233))
    text(d, (x + 98, y + 15), "NOVEMBER 2026", F_LABEL, (150, 167, 188))

    text(d, (x + 16, y + 40), "$283.00", F_BIG, WHITE)
    text(d, (x + 16, y + 90), "14 vouchers  ·  3 today", F_SMALL, (255, 255, 255, 165))

    d.line((x + 16, y + 116, x + w - 16, y + 116), fill=(255, 255, 255, 28), width=1)
    cols = [("TODAY", "$25.50"), ("AVG / VOUCHER", "$20.21"), ("AVG / DAY", "$9.43")]
    cw = (w - 32) / 3
    for i, (cap, val) in enumerate(cols):
        cx = x + 16 + cw * i
        if i:
            d.line((cx - 6, y + 128, cx - 6, y + 160), fill=(255, 255, 255, 28), width=1)
        text(d, (cx + 2, y + 128), cap, F_LABEL, (255, 255, 255, 110))
        text(d, (cx + 2, y + 142), val, F_MONEY, WHITE)


def stat_card(d, x, y, w, h, label, value, caption, color, soft):
    rrect(d, (x, y, x + w, y + h), 15, fill=WHITE, outline=LINE)
    rrect(d, (x + 12, y + 12, x + 38, y + 38), 8, fill=soft)
    icon(d, "check", x + 25, y + 25, 12, color, 2)
    text(d, (x + 12, y + 46), value, F_H, INK)
    text(d, (x + 12, y + 64), label, F_SMALL, INK_SOFT)
    text(d, (x + 12, y + 77), caption, F_TINY, MUTED)


def bar_chart(d, x, y, w, h, data, today, selected):
    left, right = x + 12, x + w - 12
    plot_top = y + 10
    base = y + h - 18
    ph = base - plot_top
    for frac in (0, 0.5, 1):
        gy = base - ph * frac
        d.line((left, gy, right, gy), fill=LINE, width=1)
    n = len(data)
    slot = (right - left) / n
    bar_w = max(2.2, slot * 0.56)
    vmax = max(data) or 1
    for i, val in enumerate(data):
        day = i + 1
        bx = left + i * slot + (slot - bar_w) / 2
        if day == selected:
            rrect(d, (left + i * slot + 1, plot_top, left + (i + 1) * slot - 1, base), 6,
                  fill=(253, 240, 241))
        if val:
            bh = max(3, (val / vmax) * (ph - 4))
            color = (230, 90, 100) if day == today else PINK_LIGHT
            rrect(d, (bx, base - bh, bx + bar_w, base), 2, fill=color)
        else:
            d.line((bx, base - 1, bx + bar_w, base - 1), fill=(238, 241, 245), width=3)
        if day == 1 or day % 5 == 0 or day == today or day == selected:
            text(d, (bx + bar_w / 2, base + 4), str(day), F_TINY,
                 RED if day in (today, selected) else MUTED, anchor="ma")


MONTH_DATA = [0, 6, 0, 0, 9, 0, 0, 7.5, 0, 0, 0, 42, 0, 0, 18, 0, 0, 12, 0, 0, 0, 6, 0, 0,
              0, 8, 25, 10, 25.5, 0, 0]


def transaction_row(d, x, y, w, time_s, amount):
    rrect(d, (x, y, x + w, y + 42), 11, fill=WHITE)
    d.ellipse((x + 10, y + 9, x + 34, y + 33), fill=RED_SOFT)
    text(d, (x + 22, y + 15), "Y", F_LABEL, RED, anchor="ma")
    text(d, (x + 42, y + 8), "You", F_ROW, INK)
    text(d, (x + 42, y + 23), time_s, F_TINY, MUTED)
    text(d, (x + w - 12, y + 14), amount, F_MONEY, GREEN, anchor="ra")


# ------------------------------------------------------------------ home
def screen_home():
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    status(d)
    header(d, "E-vouchers", "Your e-vouchers", "Read from the 913 SMS on this phone", "refresh")
    hero(d, img, 16, 104, W - 32, 172)

    stat_card(d, 16, 288, 171, 92, "Today", "$25.50", "3 vouchers", GREEN, (227, 244, 236))
    stat_card(d, 203, 288, 171, 92, "This month", "14", "$283.00 received", RED, RED_SOFT)

    text(d, (20, 400), "November earnings", F_H, INK)
    text(d, (20, 419), "Tap a day to see its total", F_TINY, MUTED)
    text(d, (W - 20, 406), "$283.00", F_H, INK, anchor="ra")
    rrect(d, (16, 436, W - 16, 586), 16, fill=WHITE)
    bar_chart(d, 16, 436, W - 32, 150, MONTH_DATA, 29, 29)

    text(d, (20, 600), "Recent", F_H, INK)
    text(d, (W - 20, 604), "See history", F_SMALL, RED, anchor="ra")
    transaction_row(d, 16, 618, W - 32, "Today · 10:30", "+$6.00")
    transaction_row(d, 16, 664, W - 32, "Today · 09:12", "+$15.50")
    transaction_row(d, 16, 710, W - 32, "Today · 08:05", "+$4.00")

    bottom_nav(d, 0)
    return img


# ------------------------------------------------------------- daily
def screen_daily():
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d._image = img
    status(d)
    header(d, "Daily report", "Sunday, 29 Nov", "Daily e-voucher total", "cal")

    # date navigator
    rrect(d, (16, 104, W - 16, 156), 14, fill=WHITE, outline=LINE)
    icon(d, "chev_l", 34, 130, 14, INK, 1.8)
    text(d, (W / 2, 122), "29 November 2026", F_H, INK, anchor="ma")
    text(d, (W / 2, 139), "Today", F_TINY, RED, anchor="ma")
    icon(d, "chev_r", W - 34, 130, 14, MUTED, 1.8)

    # week strip
    days = [("MON", "23"), ("TUE", "24"), ("WED", "25"), ("THU", "26"), ("FRI", "27"),
            ("SAT", "28"), ("SUN", "29")]
    for i, (wd, day) in enumerate(days):
        cx = 16 + i * ((W - 32) / 7) + ((W - 32) / 14)
        active = day == "29"
        if active:
            rrect(d, (cx - 18, 168, cx + 18, 208), 12, fill=INK)
        text(d, (cx, 174), wd, F_TINY, WHITE if active else MUTED, anchor="ma")
        text(d, (cx, 187), day, F_ROW, WHITE if active else INK, anchor="ma")
        if not active:
            d.ellipse((cx - 1.5, 203, cx + 1.5, 206), fill=RED if day in ("26", "27") else (220, 225, 232))

    cards = [("TOTAL", "$25.50", RED), ("VOUCHERS", "3", VIOLET), ("AVG", "$8.50", GREEN)]
    cw = (W - 32 - 16) / 3
    for i, (cap, val, color) in enumerate(cards):
        x = 16 + i * (cw + 8)
        rrect(d, (x, 222, x + cw, 292), 14, fill=WHITE, outline=LINE)
        text(d, (x + 11, 232), cap, F_LABEL, MUTED)
        text(d, (x + 11, 248), val, F_H, color)
        text(d, (x + 11, 272), "for this day", F_TINY, MUTED)

    text(d, (20, 310), "Transactions", F_H, INK)
    text(d, (W - 20, 314), "3 received", F_SMALL, MUTED, anchor="ra")

    rows = [("10:30", "+$6.00"), ("09:12", "+$15.50"), ("08:05", "+$4.00")]
    y = 332
    for t, amt in rows:
        transaction_row(d, 16, y, W - 32, f"29 Nov 2026 · {t}", amt)
        y += 50

    rrect(d, (16, 500, W - 16, 556), 14, fill=WHITE, outline=LINE)
    icon(d, "cal", 40, 528, 16, MUTED)
    text(d, (58, 518), "Pick another date", F_BODY, INK)
    text(d, (58, 534), "Use the arrows or open the calendar", F_TINY, MUTED)
    icon(d, "chev_r", W - 36, 528, 13, MUTED)

    bottom_nav(d, 1)
    return img


# ------------------------------------------------------------ monthly
def screen_monthly():
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d._image = img
    status(d)
    header(d, "Monthly report", "November 2026", "E-vouchers received this month", "share")

    rrect(d, (16, 104, W - 16, 148), 14, fill=WHITE, outline=LINE)
    icon(d, "chev_l", 36, 126, 13, INK)
    text(d, (W / 2, 118), "November 2026", F_BODY, INK, anchor="ma")
    text(d, (W / 2, 133), "calendar month", F_TINY, MUTED, anchor="ma")
    icon(d, "chev_r", W - 36, 126, 13, MUTED)

    stats = [("TOTAL", "$283.00", RED), ("VOUCHERS", "14", VIOLET),
             ("AVG / VOUCHER", "$20.21", GREEN), ("AVG / DAY", "$9.43", GOLD)]
    cw = (W - 32 - 8) / 2
    for i, (cap, val, color) in enumerate(stats):
        x = 16 + (i % 2) * (cw + 8)
        y = 162 + (i // 2) * 62
        rrect(d, (x, y, x + cw, y + 54), 14, fill=WHITE, outline=LINE)
        text(d, (x + 12, y + 10), cap, F_LABEL, MUTED)
        text(d, (x + 12, y + 24), val, F_H, color)

    text(d, (20, 290), "Daily earnings", F_H, INK)
    text(d, (20, 308), "Tap a bar to open that day", F_TINY, MUTED)
    rrect(d, (16, 326, W - 16, 486), 16, fill=WHITE)
    bar_chart(d, 16, 326, W - 32, 160, MONTH_DATA, 29, 29)

    text(d, (20, 500), "Daily breakdown", F_BODY, INK)
    text(d, (W - 20, 501), "29 Nov 2026", F_SMALL, MUTED, anchor="ra")
    text(d, (20, 516), "3 transactions  ·  $25.50", F_TINY, MUTED)

    rows = [("10:30", "+$6.00"), ("09:12", "+$15.50"), ("08:05", "+$4.00")]
    y = 536
    for t, amt in rows:
        transaction_row(d, 16, y, W - 32, f"29 Nov 2026 · {t}", amt)
        y += 46

    text(d, (W / 2, 684), "Tap a bar above to change the day", F_TINY, MUTED, anchor="ma")

    bottom_nav(d, 2)
    return img


# ------------------------------------------------------------ history
def screen_history():
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d._image = img
    status(d)
    header(d, "History", "All transactions", "Every received e-voucher", "search")

    chips = [("Today", False), ("This month", False), ("All time", True)]
    x = 16
    for name, active in chips:
        wch = 8 * len(name) + 26
        rrect(d, (x, 104, x + wch, 132), 14, fill=INK if active else WHITE,
              outline=None if active else LINE)
        text(d, (x + wch / 2, 111), name, F_SMALL, WHITE if active else MUTED, anchor="ma")
        x += wch + 7

    text(d, (20, 148), "16 vouchers", F_BODY, INK)
    text(d, (W - 20, 149), "$347.00", F_BODY, RED, anchor="ra")

    groups = [
        ("TODAY", [("10:30", "+$6.00"), ("09:12", "+$15.50"), ("08:05", "+$4.00")]),
        ("YESTERDAY", [("17:20", "+$10.00")]),
        ("27 NOV 2026", [("16:45", "+$25.00")]),
    ]
    y = 172
    for title, rows in groups:
        text(d, (20, y), title, F_LABEL, MUTED)
        d.line((20 + len(title) * 6.3, y + 5, W - 20, y + 5), fill=LINE)
        y += 14
        for t, amt in rows:
            transaction_row(d, 16, y, W - 32, f"{t}", amt)
            y += 48
        y += 6

    bottom_nav(d, 3)
    return img


# ----------------------------------------------------------- settings
def screen_settings():
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d._image = img
    status(d)
    header(d, "Settings", "App settings", "SMS access, statement import and about")

    # SMS access
    rrect(d, (16, 104, W - 16, 206), 16, fill=WHITE, outline=LINE)
    rrect(d, (28, 116, 54, 142), 8, fill=(227, 244, 236))
    icon(d, "check", 41, 129, 12, GREEN, 2)
    text(d, (64, 116), "SMS access", F_BODY, INK)
    text(d, (64, 132), "Granted  ·  last scan today 12:04", F_TINY, MUTED)
    rrect(d, (28, 150, W - 28, 180), 11, fill=INK)
    text(d, (W / 2, 159), "Scan inbox now", F_BTN, WHITE, anchor="ma")
    text(d, (28, 186), "Reads every 913 message, old and new", F_TINY, MUTED)

    # import statement
    rrect(d, (16, 218, W - 16, 322), 16, fill=WHITE, outline=LINE)
    rrect(d, (28, 230, 58, 260), 9, fill=RED_SOFT)
    icon(d, "file", 43, 245, 16, RED, 1.8)
    text(d, (70, 230), "Import operator statement", F_BODY, INK)
    text(d, (70, 247), "Fill vouchers missing from SMS", F_TINY, MUTED)
    text(d, (70, 263), "Excel .xls / .xlsx  ·  no file imported yet", F_TINY, MUTED)
    rrect(d, (28, 282, W - 28, 312), 10, fill=RED)
    text(d, (W / 2, 290), "Choose statement file", F_BTN, WHITE, anchor="ma")

    # counting rules
    rrect(d, (16, 334, W - 16, 470), 16, fill=WHITE, outline=LINE)
    text(d, (28, 344), "What is counted", F_BODY, INK)
    rules = ["Only messages from 913", 'Only "Amount is $+..."',
             "Commission and balance ignored", "Statement gaps filled on import",
             "No login, nothing uploaded"]
    y = 364
    for rule in rules:
        icon(d, "check", 35, y + 5, 10, GREEN, 1.8)
        text(d, (46, y), rule, F_SMALL, INK_SOFT)
        y += 17
    text(d, (28, 450), "Sender name is shown as “You”. The original SMS is kept.", F_TINY, MUTED)

    # about
    rrect(d, (16, 482, W - 16, 558), 16, fill=WHITE, outline=LINE)
    text(d, (28, 494), "About", F_BODY, INK)
    text(d, (28, 510), "E-Vouchers 1.0.0", F_SMALL, INK_SOFT)
    text(d, (28, 526), "com.evouchers.app  ·  offline, no account", F_TINY, MUTED)
    text(d, (28, 540), "Data stays on this phone", F_TINY, MUTED)

    text(d, (W / 2, 578), "Imported rows are marked so they are never counted twice", F_TINY, MUTED, anchor="ma")

    bottom_nav(d, 4)
    return img


def screen_import():
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    status(d)

    # back + title
    rrect(d, (16, 42, 52, 78), 12, fill=WHITE, outline=LINE)
    icon(d, "chev_l", 34, 60, 14, INK, 1.8)
    text(d, (64, 40), "SETTINGS  ·  IMPORT", F_LABEL, MUTED)
    text(d, (64, 54), "Fill missing vouchers", F_TITLE, INK)
    text(d, (20, 94), "Operator statement (.xls)", F_SMALL, MUTED)

    # file card
    rrect(d, (16, 112, W - 16, 208), 16, fill=WHITE, outline=LINE)
    rrect(d, (28, 124, 60, 156), 9, fill=RED_SOFT)
    icon(d, "file", 44, 140, 17, RED, 1.8)
    text(d, (72, 124), "ORG_252717287909_Airtime...", F_SMALL, INK)
    text(d, (72, 140), "Airtime Account for Agent  ·  USD", F_TINY, MUTED)
    text(d, (72, 156), "02 Nov – 29 Nov 2026", F_TINY, MUTED)
    text(d, (W - 28, 124), "45 rows", F_TINY, MUTED, anchor="ra")
    text(d, (W - 28, 156), "Change", F_TINY, RED, anchor="ra")

    # reconciliation
    rrect(d, (16, 220, W - 16, 334), 16, fill=WHITE, outline=LINE)
    text(d, (28, 232), "Statement check", F_BODY, INK)
    text(d, (28, 249), "Matched by receipt number, not by amount", F_TINY, MUTED)
    cols = [("42", "in file", INK), ("38", "already have", GREEN), ("4", "missing", RED)]
    cw = (W - 56) / 3
    for i, (val, cap, color) in enumerate(cols):
        x = 28 + cw * i + cw / 2
        text(d, (x, 268), val, F_BIG, color, anchor="ma")
        text(d, (x, 306), cap, F_TINY, MUTED, anchor="ma")
        if i:
            d.line((28 + cw * i, 270, 28 + cw * i, 312), fill=LINE)

    # missing list
    text(d, (20, 352), "Missing from SMS", F_H, INK)
    text(d, (W - 20, 356), "4  ·  $18.50", F_BODY, RED, anchor="ra")
    rows = [("29 Nov 2026", "07:50", "+$6.00"), ("28 Nov 2026", "17:56", "+$5.00"),
            ("27 Nov 2026", "21:16", "+$4.50"), ("26 Nov 2026", "23:14", "+$3.00")]
    y = 374
    for date_s, time_s, amt in rows:
        rrect(d, (16, y, W - 16, y + 42), 11, fill=WHITE)
        d.ellipse((26, y + 9, 50, y + 33), fill=RED_SOFT)
        icon(d, "file", 38, y + 21, 12, RED, 1.6)
        text(d, (58, y + 8), f"{date_s} · {time_s}", F_ROW, INK)
        text(d, (58, y + 23), "Imported voucher", F_TINY, MUTED)
        text(d, (W - 28, y + 14), amt, F_MONEY, GREEN, anchor="ra")
        y += 48

    # action
    rrect(d, (16, 580, W - 16, 628), 14, fill=RED)
    text(d, (W / 2, 592), "Import 4 vouchers", F_H, WHITE, anchor="ma")
    text(d, (W / 2, 610), "They will appear in History as IMPORTED", F_TINY,
         (255, 220, 224), anchor="ma")

    text(d, (20, 648), "3 bundle reversals are skipped — they are not e-voucher receipts.", F_TINY, MUTED)
    text(d, (20, 664), "Rows already received by SMS are never added again.", F_TINY, MUTED)

    return img


def frame(img, label):
    """Put the screen inside a phone frame and return a RGB tile."""
    m = 8
    tile = Image.new("RGB", (W + m * 2, H + m * 2 + 26), BG)
    d = ImageDraw.Draw(tile)
    # subtle shadow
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


def screen_customers():
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    status(d)
    header(d, "Customers", "Your customers", "Built from the sale messages you sent", "search")

    # Sales totals for the top of the screen.
    half = (W - 48) / 2
    for i, (cap, val, sub) in enumerate(
            [("SALES TODAY", "$86.50", "14 sales"),
             ("SALES THIS MONTH", "$1,204.00", "187 sales")]):
        x = 16 + i * (half + 16)
        rrect(d, (x, 104, x + half, 214), 16, fill=WHITE, outline=LINE)
        rrect(d, (x + 12, 116, x + 40, 144), 9, fill=RED_SOFT)
        icon(d, "chart", x + 26, 130, 12, RED, 2)
        text(d, (x + 12, 152), cap, F_LABEL, MUTED)
        text(d, (x + 12, 168), val, F_TITLE, INK)
        text(d, (x + 12, 196), sub, F_TINY, MUTED)

    # Rank by
    text(d, (20, 228), "RANK BY", F_LABEL, MUTED)
    x = 78
    for name, active in (("Money", True), ("Visits", False)):
        wch = 8 * len(name) + 26
        rrect(d, (x, 222, x + wch, 250), 12, fill=INK if active else WHITE,
              outline=None if active else LINE)
        text(d, (x + wch / 2, 230), name, F_SMALL, WHITE if active else MUTED, anchor="ma")
        x += wch + 7

    # Top 3 podium cards.
    money_list = [("CA", "Abdi.karim", "$312.00", "27 sales", True),
                  ("HO", "Hodan.ali", "$268.50", "41 sales", False),
                  ("FA", "Fatima", "$190.00", "19 sales", False)]
    y = 262
    for initial, name, amount, count, first in money_list:
        rrect(d, (16, y, W - 16, y + 62), 14,
              fill=RED_SOFT if first else WHITE,
              outline=None if first else LINE)
        if first:
            rrect(d, (W - 46, y + 10, W - 24, y + 32), 8, fill=RED)
            text(d, (W - 35, y + 14), "1", F_SMALL, WHITE, anchor="ma")
        else:
            rrect(d, (W - 46, y + 10, W - 24, y + 32), 8, fill=WHITE)
            text(d, (W - 35, y + 14), "2" if amount == "$268.50" else "3", F_SMALL, MUTED, anchor="ma")
        d.ellipse((30, y + 12, 68, y + 50), fill=WHITE if first else BG)
        text(d, (49, y + 24), initial, F_SMALL, RED, anchor="ma")
        text(d, (80, y + 13), name, F_ROW, INK)
        text(d, (80, y + 32), f"2526 1111 1111  ·  {count}", F_TINY, MUTED)
        text(d, (W - 58, y + 13), amount, F_MONEY, INK, anchor="ra")
        y += 70

    text(d, (20, 482), "Most frequent", F_H, INK)
    text(d, (W - 20, 486), "Hodan.ali · 41 sales", F_SMALL, MUTED, anchor="ra")

    # Ranking table.
    rows = [("1", "HO", "Hodan.ali", "41 sales", "$268.50"),
            ("2", "CA", "Abdi.karim", "27 sales", "$312.00"),
            ("3", "FA", "Fatima", "19 sales", "$190.00"),
            ("4", "YU", "Yusuf.ali", "12 sales", "$96.00")]
    y = 504
    for rank, initials, name, count, amount in rows:
        rrect(d, (16, y, W - 16, y + 58), 13, fill=WHITE, outline=LINE)
        text(d, (30, y + 22), rank, F_TINY, MUTED)
        d.ellipse((42, y + 14, 72, y + 44), fill=RED_SOFT)
        text(d, (57, y + 22), initials, F_LABEL, RED, anchor="ma")
        text(d, (82, y + 12), name, F_ROW, INK)
        text(d, (82, y + 30), f"4 sales · last 29 Nov", F_TINY, MUTED) if name == "Hodan.ali" else text(d, (82, y + 30), count, F_TINY, MUTED)
        text(d, (W - 30, y + 12), amount, F_MONEY, INK, anchor="ra")
        text(d, (W - 30, y + 32), count, F_TINY, MUTED, anchor="ra")
        y += 64

    text(d, (20, y + 6), "Swipe or tap a customer to see every sale.", F_TINY, MUTED)

    bottom_nav(d, 3)
    return img


def screen_menu_v2():
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    status(d)
    d.rectangle((W * 0.36, 0, W, H), fill=(0, 0, 0))
    # menu panel
    rrect(d, (0, 0, W * 0.78, H), 0, fill=WHITE)

    panel_w = W * 0.78
    d.ellipse((18, 30, 74, 86), fill=RED_SOFT)
    text(d, (46, 44), "Y", F_H, RED, anchor="ma")
    text(d, (88, 34), "yacquub", F_H, INK)
    text(d, (88, 58), "Signed in", F_TINY, MUTED)

    d.line((0, 104, panel_w, 104), fill=LINE)

    items = [("Customers", RED, True), ("Change password", INK, False)]
    y = 116
    for name, color, active in items:
        if active:
            rrect(d, (12, y - 6, panel_w - 12, y + 34), 11, fill=RED_SOFT)
        icon(d, "list", 30, y + 14, 14, RED if active else INK, 1.8)
        text(d, (48, y + 4), name, F_BODY, RED if active else INK)
        y += 44

    y += 8
    text(d, (24, y), "ABOUT", F_LABEL, MUTED)
    y += 16
    rrect(d, (12, y, panel_w - 12, y + 150), 14, fill=BG)
    rrect(d, (24, y + 12, 54, y + 42), 9, fill=RED_SOFT)
    text(d, (39, y + 18), "E", F_SMALL, RED, anchor="ma")
    text(d, (64, y + 14), "E-Vouchers", F_BODY, INK)
    text(d, (panel_w - 24, y + 16), "v1.0.0", F_TINY, MUTED, anchor="ra")
    text(d, (24, y + 52), "Daily and monthly totals read from", F_TINY, MUTED)
    text(d, (24, y + 68), "the 913 SMS on this phone.", F_TINY, MUTED)
    icon(d, "update", 32, y + 96, 12, RED, 1.6) if False else None
    icon(d, "search", 32, y + 96, 12, RED, 1.6)
    text(d, (44, y + 88), "Contact", F_LABEL, MUTED)
    text(d, (24, y + 106), "0717102026", F_SMALL, INK)
    text(d, (24, y + 124), "0716408296", F_SMALL, INK)

    d.line((0, H - 90, panel_w, H - 90), fill=LINE)
    rrect(d, (18, H - 72, panel_w - 18, H - 30), 13, fill=WHITE, outline=RED)
    text(d, (panel_w / 2, H - 61), "Log out", F_SMALL, RED, anchor="ma")


def screen_monthly_nav():
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    status(d)
    header(d, "Monthly report", "November 2026", "E-vouchers received this month", "share")
    text(d, (20, 150), "Same layout as now:", F_BODY, INK)
    text(d, (20, 172), "• total, vouchers, averages", F_SMALL, MUTED)
    text(d, (20, 190), "• daily chart", F_SMALL, MUTED)
    text(d, (20, 208), "• senders with their totals", F_SMALL, MUTED)
    bottom_nav(d, 2)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    screens = [
        (screen_home(), "Home"),
        (screen_daily(), "Daily report"),
        (screen_monthly(), "Monthly report"),
        (screen_history(), "History"),
        (screen_settings(), "Settings"),
        (screen_import(), "Statement import"),
    ]
    for img, name in screens:
        img.save(os.path.join(OUT_DIR, name.lower().replace(" ", "-") + ".png"))

    gap = 26
    tiles = [frame(img, name) for img, name in screens]
    tw, th = tiles[0].size
    cols = 3
    rows = 2
    sheet = Image.new("RGB", (cols * tw + (cols + 1) * gap,
                              rows * th + (rows + 1) * gap + 34), BG)
    d = ImageDraw.Draw(sheet)
    text(d, (gap, 16), "E-Vouchers - proposed layout (rough preview)", font(16, True), INK)
    text(d, (gap, 36), "5 tabs, no Customers, sender shown as “You”, statement import", F_SMALL, MUTED)

    for i, tile in enumerate(tiles):
        x = gap + (i % cols) * (tw + gap)
        y = 52 + (i // cols) * (th + gap)
        sheet.paste(tile, (x, y))
    sheet.save(OUT_SHEET)
    print(OUT_SHEET)


if __name__ == "__main__":
    main()
