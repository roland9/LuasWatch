#!/usr/bin/env python3
"""
Frame LuasWatch screenshots with official Apple device bezel overlays.

Input:  apple_bezels/*.png          (RGBA PNGs; transparent where the screen goes)
        screenshots/<device>/*.png  (raw simulator screenshots for App Store Connect)

Output: screenshots/framed/<device>/*.png  (device-framed PNGs for website & docs)
        screenshots/framed/manifest.json   (bezel & resolution metadata for index.html)

Usage:
  uv run --with pillow scripts/frame_screenshots.py
"""

from collections import deque
import json
from pathlib import Path
from PIL import Image

REPO = Path(__file__).parent.parent
BEZEL_DIR = REPO / "apple_bezels"
SS_DIR = REPO / "screenshots"
OUT_DIR = SS_DIR / "framed"

# iPhone bezels (Silver, Deep Blue, Cosmic Orange)
IPHONE_SILVER = "iPhone 17 Pro - Silver - Portrait.png"
IPHONE_BLUE = "iPhone 17 Pro - Deep Blue - Portrait.png"
IPHONE_ORANGE = "iPhone 17 Pro - Cosmic Orange - Portrait.png"

# iPad bezels
IPAD_PORTRAIT = "iPad Pro 11 - M4 - Space Gray - Portrait.png"
IPAD_LANDSCAPE = "iPad Pro 11 - M4 - Space Gray - Landscape.png"

# Apple Watch bezels
WATCH_ROSEGOLD = "Apple Watch S11 - 46mm - Aluminum Rose Gold + Sport Loop Purple Fog.png"
WATCH_TITANGOLD = "Apple Watch S11 - 46mm - Titanium Gold + Magnetic Link Sage Gray.png"

# Optional native bezels if downloaded later from Apple Design Resources:
# Place them in apple_bezels/ and this script will pick them up automatically.
OPTIONAL_WATCH_ULTRA = [
    "Apple Watch Ultra 3 - 49mm - Natural Titanium + Ocean Band.png",
    "Apple Watch Ultra 3 - 49mm - Black Titanium + Trail Loop.png",
    "Apple Watch Ultra 2 - 49mm - Natural Titanium + Alpine Loop.png",
]
OPTIONAL_IPAD_13 = "iPad Pro 13 - M4 - Space Gray - Portrait.png"

BEZEL_LABELS = {
    IPHONE_SILVER: "iPhone 17 Pro · Silver",
    IPHONE_BLUE: "iPhone 17 Pro · Deep Blue",
    IPHONE_ORANGE: "iPhone 17 Pro · Cosmic Orange",
    IPAD_PORTRAIT: "iPad Pro · Space Gray",
    IPAD_LANDSCAPE: "iPad Pro · Space Gray (Landscape)",
    WATCH_ROSEGOLD: "Apple Watch S11 46mm · Rose Gold + Purple Fog",
    WATCH_TITANGOLD: "Apple Watch S11 46mm · Titanium Gold + Sage Gray",
}

# Thoughtful colour rotation across iPhone screens for visual variety on the website
IPHONE_ASSIGNMENT: dict[str, str] = {
    "01_onboarding_welcome.png": IPHONE_SILVER,
    "02_onboarding_stations.png": IPHONE_BLUE,
    "03_live_red_heuston.png": IPHONE_ORANGE,
    "04_live_green_closest.png": IPHONE_SILVER,
    "05_leave_now_reminder.png": IPHONE_BLUE,
    "06_map_station_preview.png": IPHONE_BLUE,
    "07_map_city_centre.png": IPHONE_SILVER,
    "08_map_dublin_network.png": IPHONE_ORANGE,
    "09_stations_directory.png": IPHONE_SILVER,
    "10_stations_search.png": IPHONE_ORANGE,
}

# Secondary rotation for the 6.3" iPhone so the two iPhone sets offer even more colour pairings
IPHONE_PRO_ASSIGNMENT: dict[str, str] = {
    "01_onboarding_welcome.png": IPHONE_BLUE,
    "02_onboarding_stations.png": IPHONE_ORANGE,
    "03_live_red_heuston.png": IPHONE_SILVER,
    "04_live_green_closest.png": IPHONE_BLUE,
    "05_leave_now_reminder.png": IPHONE_ORANGE,
    "06_map_station_preview.png": IPHONE_SILVER,
    "07_map_city_centre.png": IPHONE_ORANGE,
    "08_map_dublin_network.png": IPHONE_BLUE,
    "09_stations_directory.png": IPHONE_ORANGE,
    "10_stations_search.png": IPHONE_SILVER,
}

# Alternate Apple Watch finishes & band styles across screens
WATCH_ASSIGNMENT: dict[str, str] = {
    "01_watch_live_green.png": WATCH_TITANGOLD,
    "02_watch_direction_filtered.png": WATCH_ROSEGOLD,
    "03_watch_line_stations.png": WATCH_TITANGOLD,
    "04_watch_sidebar.png": WATCH_ROSEGOLD,
    "05_watch_live_red.png": WATCH_TITANGOLD,
}

WATCH_ALT_ASSIGNMENT: dict[str, str] = {
    "01_watch_live_green.png": WATCH_ROSEGOLD,
    "02_watch_direction_filtered.png": WATCH_TITANGOLD,
    "03_watch_line_stations.png": WATCH_ROSEGOLD,
    "04_watch_sidebar.png": WATCH_TITANGOLD,
    "05_watch_live_red.png": WATCH_ROSEGOLD,
}

DEVICE_FOLDERS = [
    "iphone-18-pro-max",
    "iphone-18-pro",
    "ipad-pro-13",
    "watch-ultra-49mm",
    "watch-series-12-46mm",
    "watch-series-12-42mm",
]

_BEZEL_CACHE: dict[Path, tuple[Image.Image, Image.Image, tuple[int, int, int, int]]] = {}


def build_screen_hole_mask(bezel: Image.Image) -> tuple[Image.Image, tuple[int, int, int, int]]:
    """
    BFS from the image centre through transparent bezel pixels to find the
    exact screen hole shape (rounded corners, Dynamic Island, etc.).
    """
    pixels = bezel.load()
    w, h = bezel.size
    cx, cy = w // 2, h // 2

    visited = bytearray(w * h)
    queue = deque()

    def enqueue(x: int, y: int) -> None:
        if 0 <= x < w and 0 <= y < h:
            idx = y * w + x
            if not visited[idx]:
                visited[idx] = 1
                if pixels[x, y][3] < 128:
                    queue.append((x, y))

    enqueue(cx, cy)

    min_x, min_y = w, h
    max_x, max_y = 0, 0

    while queue:
        x, y = queue.popleft()
        if x < min_x:
            min_x = x
        if x > max_x:
            max_x = x
        if y < min_y:
            min_y = y
        if y > max_y:
            max_y = y
        enqueue(x + 1, y)
        enqueue(x - 1, y)
        enqueue(x, y + 1)
        enqueue(x, y - 1)

    # Convert visited transparent pixels into an L-mode mask image
    mask_bytes = bytes(255 if (visited[i] and pixels[i % w, i // w][3] < 128) else 0 for i in range(w * h))
    mask = Image.frombytes("L", (w, h), mask_bytes)
    # Dilate mask by 1px to avoid subpixel hairline seams under semi-transparent bezel anti-aliasing
    return mask, (min_x, min_y, max_x, max_y)


def frame_screenshot(ss_path: Path, bezel_path: Path, out_path: Path) -> tuple[int, int]:
    if bezel_path not in _BEZEL_CACHE:
        bezel = Image.open(bezel_path).convert("RGBA")
        print(f"  Building screen mask for {bezel_path.name}…", end=" ", flush=True)
        mask, bbox = build_screen_hole_mask(bezel)
        left, top, right, bottom = bbox
        print(f"hole={right - left + 1}×{bottom - top + 1} at ({left},{top})")
        _BEZEL_CACHE[bezel_path] = (bezel, mask, bbox)
    else:
        bezel, mask, bbox = _BEZEL_CACHE[bezel_path]

    left, top, right, bottom = bbox
    hole_w = right - left + 1
    hole_h = bottom - top + 1

    screenshot = Image.open(ss_path).convert("RGBA")
    if screenshot.size != (hole_w, hole_h):
        screenshot = screenshot.resize((hole_w, hole_h), Image.Resampling.LANCZOS)

    empty = Image.new("RGBA", bezel.size, (0, 0, 0, 0))
    canvas = Image.new("RGBA", bezel.size, (0, 0, 0, 0))
    canvas.paste(screenshot, (left, top))

    clipped = Image.composite(canvas, empty, mask)
    result = Image.alpha_composite(clipped, bezel)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    result.save(out_path, "PNG", optimize=True)
    return result.size


def pick_bezel(device_slug: str, filename: str, ss_path: Path) -> Path:
    if device_slug == "iphone-18-pro-max":
        return BEZEL_DIR / IPHONE_ASSIGNMENT.get(filename, IPHONE_SILVER)
    if device_slug == "iphone-18-pro":
        return BEZEL_DIR / IPHONE_PRO_ASSIGNMENT.get(filename, IPHONE_BLUE)
    if device_slug.startswith("ipad"):
        with Image.open(ss_path) as img:
            w, h = img.size
        if w > h:
            return BEZEL_DIR / IPAD_LANDSCAPE
        if (BEZEL_DIR / OPTIONAL_IPAD_13).exists():
            return BEZEL_DIR / OPTIONAL_IPAD_13
        return BEZEL_DIR / IPAD_PORTRAIT
    if device_slug == "watch-ultra-49mm":
        for opt in OPTIONAL_WATCH_ULTRA:
            if (BEZEL_DIR / opt).exists():
                return BEZEL_DIR / opt
        return BEZEL_DIR / WATCH_ASSIGNMENT.get(filename, WATCH_TITANGOLD)
    if device_slug == "watch-series-12-46mm":
        return BEZEL_DIR / WATCH_ALT_ASSIGNMENT.get(filename, WATCH_ROSEGOLD)
    if device_slug == "watch-series-12-42mm":
        return BEZEL_DIR / WATCH_ASSIGNMENT.get(filename, WATCH_TITANGOLD)
    return BEZEL_DIR / IPHONE_SILVER


def main() -> None:
    manifest: dict[str, dict] = {}
    total = 0

    for slug in DEVICE_FOLDERS:
        folder = SS_DIR / slug
        if not folder.exists():
            continue
        shots = sorted(folder.glob("*.png"))
        print(f"Framing {len(shots)} screenshot(s) in {slug}…")
        for ss_path in shots:
            bezel_path = pick_bezel(slug, ss_path.name, ss_path)
            if not bezel_path.exists():
                print(f"  SKIP {slug}/{ss_path.name} — bezel missing: {bezel_path.name}")
                continue
            out_path = OUT_DIR / slug / ss_path.name
            fw, fh = frame_screenshot(ss_path, bezel_path, out_path)
            manifest[f"{slug}/{ss_path.name}"] = {
                "bezel_file": bezel_path.name,
                "bezel_label": BEZEL_LABELS.get(bezel_path.name, bezel_path.stem),
                "framed_w": fw,
                "framed_h": fh,
            }
            total += 1
            print(f"    → framed/{slug}/{ss_path.name} ({fw}×{fh}) [{BEZEL_LABELS.get(bezel_path.name, bezel_path.stem)}]")

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    (OUT_DIR / "manifest.json").write_text(json.dumps(manifest, indent=2))
    print(f"Done. Framed {total} screenshots into {OUT_DIR}")


if __name__ == "__main__":
    main()
