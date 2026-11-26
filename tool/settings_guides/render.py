"""Render the Japanese system-settings walkthroughs. Run on macOS with Pillow."""
from pathlib import Path
import subprocess
import tempfile
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/settings_guides"
FONT_DIR = Path("/System/Library/Fonts")
FONT = next(FONT_DIR.glob("*角* W5.ttc"))
BOLD = next(FONT_DIR.glob("*角* W7.ttc"))
INK, MUTED, BLUE = "#102640", "#47607a", "#00649c"
GUIDES = {
    "ios-notifications": ("iPhone・iPad の通知", [
        ("通知を開く", "設定", ["サウンド", "通知", "集中モード"], 1, "設定の「通知」を開く", "動画の下の「端末の設定を開く」も使えます。"),
        ("RASQ を選ぶ", "通知スタイル", ["カレンダー", "RASQ", "リマインダー"], 1, "一覧から RASQ を選ぶ", "通知を受けたい場合は「通知を許可」をオンにします。"),
        ("表示場所を選ぶ", "RASQ の通知", ["ロック画面", "通知センター", "バナー"], 2, "必要な表示場所を選ぶ", "複数の場所を選べます。音やプレビューも調整できます。"),
    ]),
    "android-notifications": ("Android の通知", [
        ("アプリの通知を開く", "設定", ["ネットワーク", "通知", "ディスプレイ"], 1, "「通知」からアプリ一覧へ", "機種によって名称が異なります。設定の検索も使えます。"),
        ("RASQ を選ぶ", "アプリの通知", ["カレンダー", "RASQ", "メッセージ"], 1, "RASQ の通知を許可", "設定ガイドから RASQ の通知設定を直接開けます。"),
        ("通知の種類を選ぶ", "RASQ の通知", ["すべての通知", "通知カテゴリ", "通知ドット"], 1, "カテゴリごとに調整", "項目がある場合、音やポップアップの表示を選びます。"),
    ]),
}


def font(size, bold=False):
    return ImageFont.truetype(str(BOLD if bold else FONT), size)


def write(d, xy, msg, px, color=INK, width=800, bold=False):
    while px > 14 and d.textlength(msg, font=font(px, bold)) > width:
        px -= 1
    d.text(xy, msg, font=font(px, bold), fill=color, anchor="lm")


def frame(title, step, number, count):
    page, panel, rows, selected, action, hint = step
    img = Image.new("RGB", (960, 540), "#edf3f7")
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, 960, 76), fill=INK)
    write(d, (38, 39), title, 32, "white", bold=True)
    write(d, (850, 39), f"{number} / {count}", 23, "white")
    d.rounded_rectangle((34, 104, 535, 462), 26, fill="white")
    write(d, (65, 152), panel, 34, bold=True, width=440)
    for i, label in enumerate(rows):
        y = 200 + i * 77
        active = i == selected
        if active:
            d.rounded_rectangle((52, y-4, 513, y+57), 12, fill="#d4ecfc", outline=BLUE, width=3)
        write(d, (72, y+25), label, 28, BLUE if active else INK, width=395, bold=active)
        d.line([(484, y+18), (491, y+25), (484, y+32)], fill=BLUE if active else MUTED, width=3)
    write(d, (559, 185), page, 28, BLUE, width=366, bold=True)
    write(d, (559, 251), action, 34, width=366, bold=True)
    lines = []
    for ch in hint:
        if not lines or d.textlength(lines[-1] + ch, font=font(24)) > 360: lines.append("")
        lines[-1] += ch
    for i, line in enumerate(lines): write(d, (560, 317+34*i), line, 24, MUTED)
    d.rounded_rectangle((35, 497, 925, 506), 4, fill="#ccd8e2")
    d.rounded_rectangle((35, 497, 35+890*number//count, 506), 4, fill=BLUE)
    return img


# Only the extension controls from the contributed recording are distributed.
# Each hold is expressed in tenths of a second, matching the encoder timebase.
SAFARI = [
    ("app", 1, "設定 → アプリ → Safari", "以前の OS では、設定の一覧から Safari を開きます。", 38),
    ("extensions", 2, "「機能拡張」を開く", "Safari の設定を下にスクロールします。", 38),
    ("rasq", 3, "RASQ オートリダイレクトを選ぶ", "「これらの機能拡張を許可」の中にあります。", 38),
    ("allow-off", 4, "「機能拡張を許可」をオンにする", "スイッチをタップします。", 12),
    ("allow-on", 4, "「機能拡張を許可」をオンにする", "スイッチが緑色になったことを確認します。", 29),
    ("access", 5, "使うサイトのアクセス権を選ぶ", "アクセス権を確認して、Safari に戻ります。", 40),
]


def safari_frame(source, index, title, hint):
    img = Image.new("RGB", (960, 540), "#edf3f7")
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, 960, 76), fill=INK)
    write(d, (38, 39), "Safari の機能拡張", 32, "white", bold=True)
    write(d, (850, 39), f"{index} / 5", 23, "white")
    write(d, (40, 144), title, 38, width=880, bold=True)
    with Image.open(Path(__file__).with_name("safari") / f"{source}.png") as crop:
        crop.thumbnail((880, 178), Image.Resampling.LANCZOS)
        img.paste(crop, ((960-crop.width)//2, 290-crop.height//2))
    write(d, (40, 433), hint, 27, MUTED, width=880)
    d.rounded_rectangle((35, 497, 925, 506), 4, fill="#ccd8e2")
    d.rounded_rectangle((35, 497, 35+890*index//5, 506), 4, fill=BLUE)
    return img


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        encoder = tmp / "encode"
        subprocess.run(["xcrun", "swiftc", str(Path(__file__).with_name("encode.swift")), "-o", str(encoder)], check=True)
        for name, (title, steps) in GUIDES.items():
            frames = []
            for i, step in enumerate(steps, 1):
                f = tmp / f"{name}-{i}.png"
                frame(title, step, i, len(steps)).save(f)
                frames.extend(["45", str(f)])
            subprocess.run([str(encoder), str(OUT / (name+".mp4")), *frames], check=True)

        frames = []
        for source, index, title, hint, ticks in SAFARI:
            f = tmp / f"safari-{source}.png"
            safari_frame(source, index, title, hint).save(f)
            frames.extend([str(ticks), str(f)])
        subprocess.run([str(encoder), str(OUT / "ios-safari.mp4"), *frames], check=True)
