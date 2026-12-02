from PIL import Image, ImageDraw
import os

os.makedirs("assets/icon", exist_ok=True)
N = 4096

def drop(bg):
    img = Image.new("RGBA", (N, N), bg)
    d = ImageDraw.Draw(img)
    r = N * 0.17
    cx, cy = N / 2, N / 2 + r * 0.55
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill="white")
    d.polygon([(cx, cy - 2.1 * r),
               (cx - 0.88 * r, cy - 0.476 * r),
               (cx + 0.88 * r, cy - 0.476 * r)], fill="white")
    return img.resize((1024, 1024), Image.LANCZOS)

drop("#1565C0").convert("RGB").save("assets/icon/icon.png")
drop((0, 0, 0, 0)).save("assets/icon/icon_fg.png")
print("Created assets/icon/icon.png and icon_fg.png")