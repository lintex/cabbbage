#!/usr/bin/env python3
"""从 assets/images/logo.png 重新生成各平台启动图标。

关键换算（Android 自适应图标）：画布 108dp，但桌面只显示中心 72dp（可见区），
真正保证不被任何形状遮罩切到的安全区是中心 66dp 圆。
所以「图案占画布比例 f」在桌面看到的大小 = 108f / 72 = 1.5f。
想让 Logo 在桌面格子里约占 2/3（和美团、Notion 等常见图标一致），取 f = 0.44：
  图案 = 47.5dp = 可见区 72dp 的 66%，四周留白 17%，落在 66dp 安全区内。
之前误取 0.72 → 77.8dp > 72dp 可见区，四周被圆角遮罩切掉，看起来"太大顶出格子"。

比例 fraction：紧裁剪后的 Logo 占目标方块边长的比例。
- Android 自适应前景：透明底，取 0.44（= 可见区 66%）
- 其余平台无 108dp→72dp 的裁切，直接按"图案占格子约 2/3"取 0.66~0.68
- 网页 maskable 安全区 80%，0.66 也安全

用法：python3 tools/gen_icons.py
"""

import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "images", "logo.png")
WHITE = (255, 255, 255, 255)
TRANSPARENT = (0, 0, 0, 0)

# —— 各平台图案占比 ——
FG_FRAC = 0.44      # Android 自适应前景（透明底）。×1.5 后 = 桌面可见区 66%
LEGACY_FRAC = 0.66  # Android 旧版白底 / Windows ICO
WEB_FRAC = 0.66     # 网页常规图标 / favicon
MASK_FRAC = 0.66    # 网页 maskable 图标（80% 安全区内）
PLAY_FRAC = 0.66    # Play Store 512
IOS_FRAC = 0.68     # iOS 白底
MAC_FRAC = 0.68     # macOS 透明底


def load_logo() -> Image.Image:
    im = Image.open(SRC).convert("RGBA")
    bbox = im.getbbox()
    if bbox:
        im = im.crop(bbox)
    return im


LOGO = load_logo()


def render(size: int, fraction: float, bg) -> Image.Image:
    canvas = Image.new("RGBA", (size, size), bg)
    side = round(size * fraction)
    logo = LOGO.resize((side, side), Image.LANCZOS)
    off = ((size - side) // 2, (size - side) // 2)
    canvas.alpha_composite(logo, off)
    return canvas


def save(im: Image.Image, rel: str) -> None:
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path)
    print(f"wrote {rel} {im.size}")


def gen_android() -> None:
    res = "android/app/src/main/res"
    # 自适应前景：透明底，108dp 换算尺寸
    fg = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}
    for density, size in fg.items():
        save(render(size, FG_FRAC, TRANSPARENT), f"{res}/mipmap-{density}/ic_launcher_foreground.png")
    # 旧版白底图标（Android 7 及以下）
    legacy = {"ldpi": 36, "mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    for density, size in legacy.items():
        save(render(size, LEGACY_FRAC, WHITE), f"{res}/mipmap-{density}/ic_launcher.png")
    # Play Store 512
    save(render(512, PLAY_FRAC, WHITE), f"{res}/playstore-icon.png")


def gen_web() -> None:
    for size in (192, 512):
        save(render(size, WEB_FRAC, WHITE), f"web/icons/Icon-{size}.png")
        save(render(size, MASK_FRAC, WHITE), f"web/icons/Icon-maskable-{size}.png")
    save(render(16, WEB_FRAC, WHITE), "web/favicon.png")


def gen_ios() -> None:
    base = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    # (文件名, 像素尺寸)
    slots = [
        ("icon-20@2x.png", 40), ("icon-20@3x.png", 60),
        ("icon-29@2x.png", 58), ("icon-29@3x.png", 87),
        ("icon-38@2x.png", 76), ("icon-38@3x.png", 114),
        ("icon-40@2x.png", 80), ("icon-40@3x.png", 120),
        ("icon-60@2x.png", 120), ("icon-60@3x.png", 180),
        ("icon-64@2x.png", 128), ("icon-64@3x.png", 192),
        ("icon-68@2x.png", 136),
        ("icon-76@2x.png", 152),
        ("icon-83.5@2x.png", 167),
        ("icon-1024.png", 1024),
    ]
    for name, size in slots:
        save(render(size, IOS_FRAC, WHITE), f"{base}/{name}")


def gen_macos() -> None:
    base = "macos/Runner/Assets.xcassets/AppIcon.appiconset"
    for size in (16, 32, 64, 128, 256, 512, 1024):
        save(render(size, MAC_FRAC, TRANSPARENT), f"{base}/app_icon_{size}.png")


def gen_windows() -> None:
    ico = render(256, LEGACY_FRAC, WHITE)
    path = os.path.join(ROOT, "windows/runner/resources/app_icon.ico")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    ico.save(path, sizes=[(16, 16), (32, 32), (48, 48), (256, 256)])
    print("wrote windows/runner/resources/app_icon.ico")


if __name__ == "__main__":
    gen_android()
    gen_web()
    gen_ios()
    gen_macos()
    gen_windows()
    print("done.")
