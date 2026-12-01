#!/usr/bin/env python3
"""Render the README and marketplace images from the plugin's real UI.

tools/preview/shell.qml shows the real bar widget and panel on a made-up
desktop (a stock theme's wallpaper under a stand-in for the Omarchy bar)
with a fictional calendar, and grabs them. No calendar service is asked
and nothing is written. Each run uses a stock Omarchy theme, generated with
Omarchy's own templates into a throwaway HOME, so the images never show
the theme in use here. Fonts and the shell's settings still come from
~/.config, but not the plugin's own (~/.config/omacal: feeds, keys).

Quickshell is scaled to draw at exactly the device scale wanted, and the
windows are grabbed directly, so nothing is resampled. It needs a running
Wayland session, since the desktop is a layer-shell surface: it is on
screen for a few seconds and never takes the keyboard.

    preview.png               the bar on a desktop, naming the next event,
                              with the panel open beneath it. The
                              marketplace card shows only a band from the
                              middle, about 2.7 times as wide as it is
                              tall, so the bar and the month grid sit in
                              that band, below a title.
    screenshots/panel.png     the panel, the edit form, the settings and
    screenshots/edit.png      the quick-add card at twice their size, and
    screenshots/settings.png  the bar's label, for the README.
    screenshots/quick-add.png
    screenshots/bar.png

    tools/render-preview.py [--only hero|screenshots]... [--now YYYY-MM-DDTHH:MM] [--keep DIR]
"""

import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw, ImageFilter, ImageFont


ROOT = Path(__file__).resolve().parent.parent
OMARCHY = Path(os.environ.get("OMARCHY_PATH", "/usr/share/omarchy"))
SHELL = OMARCHY / "shell"
THEMES = OMARCHY / "themes"

THEME, WALLPAPER = "ristretto", "1-color-curves.webp"
HERO_SCALE = 2
SHOT_SCALE = 2
SCREENSHOTS = ["panel", "edit", "settings", "quick-add"]


def monitor_scale():
    monitors = json.loads(subprocess.check_output(["hyprctl", "monitors", "-j"]))
    focused = next((m for m in monitors if m.get("focused")), monitors[0])
    return float(focused["scale"])


def theme_colors(theme):
    colors = {}
    for line in (THEMES / theme / "colors.toml").read_text().splitlines():
        m = re.match(r'\s*([a-z_]+)\s*=\s*"(#[0-9A-Fa-f]{6})"', line)
        if m:
            colors[m.group(1)] = m.group(2)
    return colors


def fake_home(work, theme):
    """A HOME whose current theme is a stock one, rendered from templates.

    ~/.config comes along entry by entry, for the fonts and the shell's
    settings, except the plugin's own: its feeds and keys stay out."""
    home = Path(tempfile.mkdtemp(prefix=f"home-{theme}.", dir=work))
    state = home / ".local/state/omarchy/current"
    (state / "next-theme").mkdir(parents=True)
    config = home / ".config"
    config.mkdir()
    for entry in (Path.home() / ".config").iterdir():
        if entry.name != "omacal":
            (config / entry.name).symlink_to(entry)
    (config / "omacal").mkdir()
    (home / ".local/share").symlink_to(Path.home() / ".local/share")
    for name in ("colors.toml", "shell.toml"):
        if (THEMES / theme / name).exists():
            shutil.copy(THEMES / theme / name, state / "next-theme" / name)
    subprocess.run([str(OMARCHY / "bin/omarchy-theme-set-templates")], check=True,
                   env=dict(os.environ, HOME=str(home), XDG_CONFIG_HOME=str(config), OMARCHY_PATH=str(OMARCHY)))
    if (THEMES / theme / "shell.toml").exists():
        shutil.copy(THEMES / theme / "shell.toml", state / "next-theme/shell.toml")
    (state / "next-theme").rename(state / "theme")
    return home


def run(work, scale, shots, now, wallpaper=None):
    """Runs the harness once; returns its output directory and the geometry."""
    home = fake_home(work, THEME)
    cfg = Path(tempfile.mkdtemp(prefix=f"cfg-{scale}x.", dir=work))
    (cfg / "Commons").symlink_to(SHELL / "Commons")
    (cfg / "Ui").symlink_to(SHELL / "Ui")
    (cfg / "plugin").symlink_to(ROOT)
    (cfg / "shell.qml").write_text((ROOT / "tools/preview/shell.qml").read_text())
    out = cfg / "out"
    out.mkdir()
    env = dict(os.environ, HOME=str(home), XDG_CONFIG_HOME=str(home / ".config"),
               OMACAL_PREVIEW_OUT=str(out), OMACAL_PREVIEW_SHOTS=",".join(shots),
               OMACAL_PREVIEW_WALLPAPER=str(wallpaper or ""), OMACAL_PREVIEW_NOW=now,
               QT_SCALE_FACTOR=f"{scale / monitor_scale():.6f}")
    log = subprocess.run(["timeout", "90s", "quickshell", "-p", str(cfg), "--no-color"],
                         env=env, capture_output=True, text=True)
    text = log.stdout + log.stderr
    # A script error in the plugin is a bug even when an image comes out.
    errors = [line for line in text.splitlines()
              if re.search(r"TypeError|ReferenceError|SyntaxError|is not a function|is not defined|not attached to a window|Unable to assign", line)]
    if errors:
        sys.exit("QML errors while rendering:\n" + "\n".join(errors))
    geometry = None
    for line in text.splitlines():
        if "OMACAL-GEOMETRY " in line:
            geometry = json.loads(line.split("OMACAL-GEOMETRY ", 1)[1])
    names = [n for s in shots for n in (["desktop", "desktop-card"] if s == "desktop" else [s])]
    for name in names:
        if not (out / f"{name}.png").exists():
            sys.exit(f"missing {name}.png\n{text}")
    return out, geometry


def font(size, weight="Regular"):
    for family in (f"IBM Plex Sans:style={weight}", f"sans:style={weight}"):
        path = subprocess.check_output(["fc-match", "-f", "%{file}", family], text=True)
        if path:
            return ImageFont.truetype(path, size)


def rgb(hex_):
    return tuple(int(hex_[i:i + 2], 16) for i in (1, 3, 5))


def rounded(image, radius, corners=(True, True, True, True)):
    """Rounds the chosen corners: top left, top right, bottom left, bottom right."""
    w, h = image.size
    big = 4  # drawn large and scaled down, for a smooth edge
    mask = Image.new("L", (w * big, h * big), 255)
    draw = ImageDraw.Draw(mask)
    r = radius * big
    spots = ((0, 0), (w * big - r, 0), (0, h * big - r), (w * big - r, h * big - r))
    for on, (x, y), (cx, cy) in zip(corners, spots, ((r, r), (0, r), (r, 0), (0, 0))):
        if on:
            draw.rectangle((x, y, x + r, y + r), fill=0)
            draw.ellipse((x + cx - r, y + cy - r, x + cx + r, y + cy + r), fill=255)
    image = image.convert("RGBA")
    image.putalpha(mask.resize((w, h), Image.LANCZOS))
    return image


def shadow(canvas, box, radius, blur, opacity):
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).rounded_rectangle(box, radius, fill=(0, 0, 0, int(255 * opacity)))
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(blur)))


def stacked(out, g, s):
    """The desktop with the panel's card laid over it where it opened."""
    desk = Image.open(out / "desktop.png").convert("RGBA")
    card = Image.open(out / "desktop-card.png").convert("RGBA")
    desk.alpha_composite(card, (round(g["card"]["x"] * s), round(g["card"]["y"] * s)))
    return desk


def hero(work, now, s=HERO_SCALE):
    """The bar on a desktop, the panel open beneath it, under a title."""
    wallpaper = THEMES / THEME / "backgrounds" / WALLPAPER
    out, g = run(work, s, ["desktop"], now, wallpaper)
    desk = stacked(out, g, s)

    W, H, left, top = 2560, 1600, 180, 360
    colors = theme_colors(THEME)
    canvas = Image.open(wallpaper).convert("RGB")
    scale = max(W / canvas.width, H / canvas.height)
    canvas = canvas.resize((round(canvas.width * scale), round(canvas.height * scale)), Image.LANCZOS)
    canvas = canvas.crop(((canvas.width - W) // 2, (canvas.height - H) // 2, (canvas.width - W) // 2 + W, (canvas.height - H) // 2 + H))
    canvas = canvas.filter(ImageFilter.GaussianBlur(40))
    canvas = Image.blend(canvas, Image.new("RGB", (W, H), rgb(colors["background"])), 0.72).convert("RGBA")

    # The middle of the top of the screen: the clock with its event, and
    # the panel opened beneath it.
    middle = round((g["card"]["x"] + g["card"]["width"] / 2) * s)
    x0 = min(max(0, middle - (W - left) // 2), desk.width - (W - left))
    view = desk.crop((x0, 0, x0 + W - left, H - top))
    view = rounded(view, 30, (True, False, False, False))
    shadow(canvas, (left, top, W + 60, H + 60), 30, 36, 0.55)
    canvas.alpha_composite(view, (left, top))

    draw = ImageDraw.Draw(canvas)
    draw.text((left, 118), "Calendar for Omarchy", font=font(92, "SemiBold"), fill=rgb(colors["foreground"]))
    draw.text((left + 4, 236), "Your calendars in the Omarchy clock, with the next event in the bar.",
              font=font(40), fill=rgb(colors["foreground"]) + (170,))
    return canvas.convert("RGB")


def screenshots(work, now):
    """The README's images: the panel's views and the quick-add card at
    twice their size, and the clock's label cut from the bar."""
    s = SHOT_SCALE
    wallpaper = THEMES / THEME / "backgrounds" / WALLPAPER
    out, g = run(work, s, ["desktop"] + SCREENSHOTS, now, wallpaper)
    images = {name: Image.open(out / f"{name}.png").convert("RGBA") for name in SCREENSHOTS}
    # The label and a little of the bar around it.
    pad = 24
    w, bar = g["widget"], g["bar"]["height"]
    desk = Image.open(out / "desktop.png").convert("RGBA")
    images["bar"] = desk.crop((round((w["x"] - pad) * s), 0, round((w["x"] + w["width"] + pad) * s), round(bar * s)))
    return images


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--keep", help="keep the work directory here")
    parser.add_argument("--only", choices=["hero", "screenshots"], action="append")
    parser.add_argument("--hero-scale", type=float, default=HERO_SCALE, help="device pixels per point in preview.png")
    parser.add_argument("--now", default="2026-11-19T10:48", help="the moment shown, YYYY-MM-DDTHH:MM")
    args = parser.parse_args()
    work = Path(tempfile.mkdtemp(prefix="omacal-preview."))
    try:
        for key in args.only or ["hero", "screenshots"]:
            if key == "hero":
                image = hero(work, args.now, args.hero_scale)
                image.save(ROOT / "preview.png", optimize=True)
                print(f"preview.png: {image.width}x{image.height}")
            else:
                for name, image in screenshots(work, args.now).items():
                    image.save(ROOT / "screenshots" / f"{name}.png", optimize=True)
                    print(f"screenshots/{name}.png: {image.width}x{image.height}")
    finally:
        if args.keep:
            shutil.copytree(work, args.keep, dirs_exist_ok=True, symlinks=True)
        shutil.rmtree(work)


if __name__ == "__main__":
    main()
