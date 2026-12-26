# אייקון: שקית קניות קרם עם ירקות, על אדום עגבנייה. 1024x1024 בלי אלפא.
from pathlib import Path
from PIL import Image, ImageDraw

S = 4
N = 1024 * S
RED, CREAM, GREEN, DARK, ORANGE, TOMATO = (214, 55, 38), (255, 247, 232), (62, 156, 74), (38, 110, 52), (250, 148, 40), (232, 62, 46)
img = Image.new("RGB", (N, N), RED)
d = ImageDraw.Draw(img)


def p(*pts):
    return [(x * S, y * S) for x, y in pts]


def e(x, y, rx, ry, fill):
    d.ellipse([(x - rx) * S, (y - ry) * S, (x + rx) * S, (y + ry) * S], fill=fill)


# עלים של כרישה וברוקולי
for x, y, r in [(330, 300, 85), (415, 250, 95), (505, 310, 80)]:
    e(x, y, r, r, GREEN)
d.line(p((415, 300), (430, 520)), fill=DARK, width=60 * S)
# גזר
d.polygon(p((585, 230), (700, 270), (545, 540)), fill=ORANGE)
for tip in [(640, 130), (700, 150), (745, 205)]:
    d.line(p((645, 250), tip), fill=GREEN, width=34 * S)
    e(*tip, 17, 17, GREEN)
# עגבנייה
e(690, 420, 116, 110, CREAM)
e(690, 420, 102, 97, TOMATO)
e(740, 385, 16, 24, (255, 170, 150))
d.polygon(p((690, 345), (650, 300), (690, 318), (715, 285), (720, 320), (760, 312)), fill=DARK)
# השקית
d.polygon(p((232, 440), (792, 440), (746, 872), (278, 872)), fill=CREAM)
d.polygon(p((232, 440), (792, 440), (786, 496), (238, 496)), fill=(240, 222, 196))
d.arc([380 * S, 520 * S, 644 * S, 730 * S], 0, 180, fill=RED, width=38 * S)
e(399, 625, 19, 19, RED)
e(625, 625, 19, 19, RED)

img.resize((1024, 1024), Image.LANCZOS).save(Path(__file__).resolve().parent.parent / "Assets.xcassets/AppIcon.appiconset/icon.png")
