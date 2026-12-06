"""perf_main.dart の TL が使う画像を作る (D-826)。

  python3 tool/web/perf/assets.py <置き場>

- avatar/0..59.jpg   400x400(SNS のアバターの元の大きさ。アプリは 40px ほどで出す)
- media/0..399.jpg   1600x1200(投稿の写真。TL のタイルは 300px ほど)
- emoji/0..29.gif    128x128・16 枚の動く絵文字(アプリは 20px ほどの高さで出す)/ 同じ絵の .png(止まった 1 枚)
"""

import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def noise_image(w, h, seed):
    rnd = random.Random(seed)
    img = Image.new("RGB", (w, h), (rnd.randrange(256), rnd.randrange(256), rnd.randrange(256)))
    d = ImageDraw.Draw(img)
    for _ in range(60):
        x, y = rnd.randrange(w), rnd.randrange(h)
        r = rnd.randrange(w // 20, w // 3)
        d.ellipse((x - r, y - r, x + r, y + r), fill=(rnd.randrange(256), rnd.randrange(256), rnd.randrange(256)))
    return img


def main(root):
    root = Path(root)
    for sub in ("avatar", "media", "emoji"):
        (root / sub).mkdir(parents=True, exist_ok=True)
    for i in range(60):
        noise_image(400, 400, i).save(root / f"avatar/{i}.jpg", quality=85)
    for i in range(400):
        noise_image(1600, 1200, 1000 + i).save(root / f"media/{i}.jpg", quality=80)
    for i in range(30):
        frames = []
        for f in range(16):
            img = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
            d = ImageDraw.Draw(img)
            rnd = random.Random(i)
            c = (rnd.randrange(256), rnd.randrange(256), rnd.randrange(256), 255)
            r = 30 + 30 * abs(8 - f) / 8
            d.ellipse((64 - r, 64 - r, 64 + r, 64 + r), fill=c)
            frames.append(img)
        frames[0].save(root / f"emoji/{i}.gif", save_all=True, append_images=frames[1:], duration=60, loop=0, disposal=2)
        frames[0].save(root / f"emoji/{i}.png")


if __name__ == "__main__":
    main(sys.argv[1])
