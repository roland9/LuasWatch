#!/usr/bin/env python3
"""
Generate screenshots/index.html showcasing all device-framed screenshots
produced by scripts/frame_screenshots.py (with direct download links for
both the framed website PNGs and the raw App Store Connect PNGs).

Usage:
  python3 scripts/build_gallery.py
"""

import glob
import html
import json
import os
import shutil
import struct
from pathlib import Path

REPO = Path(__file__).parent.parent
SS_DIR = REPO / "screenshots"
FRAMED_DIR = SS_DIR / "framed"


def png_size(path: Path) -> tuple[int, int]:
    with open(path, "rb") as f:
        header = f.read(24)
    return struct.unpack(">II", header[16:24])


DEVICES = [
    ("iphone-18-pro-max", "iPhone 18 Pro Max (6.9\")", "Framed in Silver, Deep Blue & Cosmic Orange · Raw 1320×2868 for App Store", "ios"),
    ("iphone-18-pro", "iPhone 18 Pro (6.3\")", "Framed in Deep Blue, Cosmic Orange & Silver · Exact 1206×2622 1:1 bezel fit", "ios"),
    ("ipad-pro-13", "iPad Pro 13-inch (M5)", "Framed in Space Gray · Raw 2064×2752 for App Store iPad", "ipad"),
    ("watch-series-12-46mm", "Apple Watch Series 12 (46mm)", "Framed in Rose Gold + Purple Fog & Titanium Gold + Sage Gray · Exact 416×496 1:1 bezel fit", "watchos"),
    ("watch-ultra-49mm", "Apple Watch Ultra 4 (49mm)", "Framed in Titanium Gold & Rose Gold (46mm fallback; swap in Ultra 49mm bezel when downloaded) · Raw 422×514", "watchos"),
    ("watch-series-12-42mm", "Apple Watch Series 12 (42mm)", "Framed in Titanium Gold & Rose Gold (46mm fallback; swap in 42mm bezel when downloaded) · Raw 374×446", "watchos"),
]

CAPTIONS = {
    "01_onboarding_welcome.png": (
        "Welcome & Location Onboarding",
        "First-launch explanation screen with the updated bold tram app icon before requesting GPS permission.",
    ),
    "02_onboarding_stations.png": (
        "Choose Your Stop (Live Preview)",
        "Onboarding stations view highlighting the nearest Dublin stop with live tram arrivals.",
    ),
    "03_live_red_heuston.png": (
        "Live Board — Red Line (Heuston)",
        "Recessed amber LED departure board for Heuston with top Favourites rail and walking distance.",
    ),
    "04_live_green_closest.png": (
        "Live Board — Green Line (Closest)",
        "Auto-detected nearest stop (St. Stephen's Green) showing walking time and dimmed unreachable trams.",
    ),
    "05_leave_now_reminder.png": (
        "Leave Now Reminder Sheet",
        "Tap any upcoming tram to schedule a local walk-time + buffer departure alert.",
    ),
    "06_map_station_preview.png": (
        "Network Map — Live Station Preview",
        "Interactive Dublin map zoomed on St. Stephen's Green with a floating live LED departure card.",
    ),
    "07_map_city_centre.png": (
        "Network Map — City Centre Detail",
        "Smoothed twin-rail tracks, Abbey Street Red/Green crossing, and the Green Line one-way loop.",
    ),
    "08_map_dublin_network.png": (
        "Network Map — Full Dublin Network",
        "All 67 Red and Green Line stops across Greater Dublin from Saggart & Tallaght to Bride's Glen.",
    ),
    "09_stations_directory.png": (
        "Stations Directory & iCloud Favourites",
        "Automatic Closest/Other Line shortcuts, iCloud-synced Favourites, Recently Viewed, and line lists.",
    ),
    "10_stations_search.png": (
        "Instant Station Search",
        "Search all 67 Luas stops by name, short code, or diacritics (e.g. O'Connell stops).",
    ),
    "01_watch_live_green.png": (
        "Watch — Live Green Line",
        "Glanceable Inbound & Outbound departures at St. Stephen's Green with green route gradient.",
    ),
    "02_watch_direction_filtered.png": (
        "Watch — Single-Direction Filter",
        "Filtered Inbound-only timetable with direction toggle and synced Favourite heart.",
    ),
    "03_watch_line_stations.png": (
        "Watch — Vertical Line Switcher",
        "Swipe vertically to jump straight to any stop on the current Luas line.",
    ),
    "04_watch_sidebar.png": (
        "Watch — Favourites & Nearby Sidebar",
        "Quick access to iCloud-synced Favourites, Closest Station, and Red/Green Line browsers.",
    ),
    "05_watch_live_red.png": (
        "Watch — Live Red Line",
        "Real-time Red Line departures with glowing red route gradient and overflow indicator.",
    ),
}


def main() -> None:
    logo_src = REPO / "LuasWatchiOS/Assets.xcassets/AppLogo.imageset/AppLogo@3x.png"
    if logo_src.exists():
        shutil.copyfile(logo_src, SS_DIR / "icon.png")

    manifest_path = FRAMED_DIR / "manifest.json"
    manifest = json.loads(manifest_path.read_text()) if manifest_path.exists() else {}

    groups = []
    total_count = 0
    platform_counts = {"ios": 0, "ipad": 0, "watchos": 0}

    for slug, name, subtitle, platform in DEVICES:
        framed_folder = FRAMED_DIR / slug
        raw_folder = SS_DIR / slug
        files = sorted(framed_folder.glob("*.png"))
        items = []
        framed_dims = set()
        raw_dims = set()

        for p in files:
            fname = p.name
            fw, fh = png_size(p)
            framed_dims.add(f"{fw}×{fh}")
            raw_path = raw_folder / fname
            rw, rh = png_size(raw_path) if raw_path.exists() else (fw, fh)
            raw_dims.add(f"{rw}×{rh}")
            kb = p.stat().st_size / 1024.0
            title, desc = CAPTIONS.get(fname, (fname, ""))
            meta = manifest.get(f"{slug}/{fname}", {})
            bezel_label = meta.get("bezel_label", "Apple Bezel")

            items.append(
                {
                    "src": f"framed/{slug}/{fname}",
                    "raw_src": f"{slug}/{fname}",
                    "filename": fname,
                    "title": title,
                    "desc": desc,
                    "bezel": bezel_label,
                    "fw": fw,
                    "fh": fh,
                    "rw": rw,
                    "rh": rh,
                    "size": f"{kb/1024:.1f} MB" if kb >= 1024 else f"{kb:.0f} KB",
                    "device": name,
                    "slug": slug,
                    "platform": platform,
                }
            )
            total_count += 1
            platform_counts[platform] += 1

        groups.append(
            {
                "slug": slug,
                "name": name,
                "subtitle": subtitle,
                "platform": platform,
                "framed_res": ", ".join(sorted(framed_dims)),
                "raw_res": ", ".join(sorted(raw_dims)),
                "items": items,
            }
        )

    all_items_json = json.dumps([it for g in groups for it in g["items"]])

    sections_html = []
    idx = 0
    for g in groups:
        is_watch = g["platform"] == "watchos"
        is_ipad = g["platform"] == "ipad"
        grid_cls = "grid watch-grid" if is_watch else ("grid ipad-grid" if is_ipad else "grid phone-grid")
        cards = []
        for it in g["items"]:
            thumb_cls = "thumb-wrap watch-thumb" if is_watch else "thumb-wrap"
            cards.append(
                f"""
        <article class="card" data-platform="{it['platform']}" data-device="{it['slug']}">
          <a class="{thumb_cls}" href="{html.escape(it['src'])}" onclick="openLightbox({idx}); return false;">
            <img src="{html.escape(it['src'])}" alt="{html.escape(it['device'] + ' - ' + it['title'])}" loading="lazy" />
          </a>
          <div class="card-body">
            <div class="card-top">
              <h3>{html.escape(it['title'])}</h3>
            </div>
            <div class="bezel-tag">{html.escape(it['bezel'])}</div>
            <p>{html.escape(it['desc'])}</p>
            <div class="card-footer">
              <span class="meta">{it['fw']}×{it['fh']} · {it['size']}</span>
              <div class="links">
                <a class="dl" href="{html.escape(it['src'])}" download>Framed PNG</a>
                <a class="dl-raw" href="{html.escape(it['raw_src'])}" download>Raw ({it['rw']}×{it['rh']})</a>
              </div>
            </div>
          </div>
        </article>"""
            )
            idx += 1

        sections_html.append(
            f"""
    <section class="device-section" data-platform="{g['platform']}" data-device="{g['slug']}">
      <div class="section-header">
        <div>
          <h2>{html.escape(g['name'])}</h2>
          <p class="subtitle">{html.escape(g['subtitle'])}</p>
        </div>
        <div class="section-meta">
          <span class="pill">Framed {html.escape(g['framed_res'])} px</span>
          <span class="pill muted-pill">Raw {html.escape(g['raw_res'])} px</span>
          <span class="pill">{len(g['items'])} shots</span>
        </div>
      </div>
      <div class="{grid_cls}">
        {"".join(cards)}
      </div>
    </section>"""
        )

    page = f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>LuasWatch 3.0 — Framed Device Screenshots</title>
  <style>
    :root {{
      --bg: #0c0e12;
      --surface: #161a20;
      --surface-2: #1e232b;
      --border: #2a313c;
      --text: #f3f5f8;
      --muted: #98a2b3;
      --amber: #ffc20a;
    }}
    * {{ box-sizing: border-box; }}
    body {{
      margin: 0;
      font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", "Segoe UI", Roboto, sans-serif;
      background: var(--bg);
      color: var(--text);
      line-height: 1.5;
    }}
    header {{
      position: sticky;
      top: 0;
      z-index: 20;
      background: rgba(12, 14, 18, 0.88);
      backdrop-filter: blur(14px);
      -webkit-backdrop-filter: blur(14px);
      border-bottom: 1px solid var(--border);
      padding: 18px 24px;
    }}
    .header-inner {{
      max-width: 1440px;
      margin: 0 auto;
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 16px;
    }}
    .brand {{ display: flex; align-items: center; gap: 14px; }}
    .brand-icon {{
      width: 44px;
      height: 44px;
      border-radius: 11px;
      border: 1px solid rgba(255,255,255,0.12);
      object-fit: cover;
    }}
    h1 {{ margin: 0; font-size: 1.25rem; letter-spacing: -0.02em; }}
    .tagline {{ margin: 2px 0 0; color: var(--muted); font-size: 0.88rem; }}
    .filters {{ display: flex; flex-wrap: wrap; gap: 8px; }}
    .filter-btn {{
      appearance: none;
      border: 1px solid var(--border);
      background: var(--surface);
      color: var(--text);
      padding: 7px 14px;
      border-radius: 999px;
      font-size: 0.85rem;
      font-weight: 600;
      cursor: pointer;
      transition: all 0.15s ease;
    }}
    .filter-btn:hover {{ border-color: var(--amber); }}
    .filter-btn.active {{
      background: var(--amber);
      border-color: var(--amber);
      color: #0c0e12;
    }}
    main {{
      max-width: 1440px;
      margin: 0 auto;
      padding: 28px 24px 72px;
    }}
    .summary-bar {{
      display: flex;
      flex-wrap: wrap;
      gap: 12px;
      margin-bottom: 28px;
    }}
    .stat {{
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: 12px;
      padding: 10px 16px;
      font-size: 0.86rem;
      color: var(--muted);
    }}
    .stat strong {{ color: var(--text); margin-right: 4px; }}
    .device-section {{ margin-bottom: 52px; }}
    .section-header {{
      display: flex;
      flex-wrap: wrap;
      align-items: flex-end;
      justify-content: space-between;
      gap: 12px;
      margin-bottom: 20px;
      padding-bottom: 12px;
      border-bottom: 1px solid var(--border);
    }}
    .section-header h2 {{ margin: 0; font-size: 1.35rem; letter-spacing: -0.015em; }}
    .subtitle {{ margin: 3px 0 0; color: var(--muted); font-size: 0.88rem; }}
    .section-meta {{ display: flex; gap: 8px; flex-wrap: wrap; }}
    .pill {{
      background: var(--surface-2);
      border: 1px solid var(--border);
      color: var(--amber);
      font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
      font-size: 0.76rem;
      font-weight: 600;
      padding: 4px 10px;
      border-radius: 999px;
    }}
    .muted-pill {{ color: var(--muted); }}
    .grid {{ display: grid; gap: 22px; }}
    .phone-grid {{ grid-template-columns: repeat(auto-fill, minmax(250px, 1fr)); }}
    .ipad-grid {{ grid-template-columns: repeat(auto-fill, minmax(340px, 1fr)); }}
    .watch-grid {{ grid-template-columns: repeat(auto-fill, minmax(235px, 1fr)); }}
    .card {{
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: 18px;
      overflow: hidden;
      display: flex;
      flex-direction: column;
      transition: transform 0.15s ease, border-color 0.15s ease;
    }}
    .card:hover {{
      transform: translateY(-2px);
      border-color: rgba(255, 194, 10, 0.45);
    }}
    .thumb-wrap {{
      display: flex;
      align-items: center;
      justify-content: center;
      background: radial-gradient(circle at 50% 35%, #191e27 0%, #090b0f 100%);
      padding: 20px 18px;
      text-decoration: none;
    }}
    .thumb-wrap img {{
      width: 100%;
      height: auto;
      display: block;
      filter: drop-shadow(0 14px 26px rgba(0, 0, 0, 0.65));
    }}
    .watch-thumb img {{ max-width: 190px; }}
    .card-body {{
      padding: 14px 16px 16px;
      display: flex;
      flex-direction: column;
      flex: 1;
    }}
    .card-top {{ display: flex; align-items: flex-start; justify-content: space-between; gap: 8px; }}
    .card h3 {{ margin: 0; font-size: 0.96rem; font-weight: 600; }}
    .bezel-tag {{
      margin-top: 5px;
      display: inline-block;
      align-self: flex-start;
      font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
      font-size: 0.72rem;
      color: var(--amber);
      background: rgba(255, 194, 10, 0.10);
      border: 1px solid rgba(255, 194, 10, 0.28);
      padding: 2px 8px;
      border-radius: 999px;
    }}
    .card p {{
      margin: 8px 0 12px;
      font-size: 0.83rem;
      color: var(--muted);
      flex: 1;
    }}
    .card-footer {{
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
      padding-top: 10px;
      border-top: 1px solid rgba(255,255,255,0.06);
      font-size: 0.74rem;
    }}
    .meta {{
      color: var(--muted);
      font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    }}
    .links {{ display: flex; gap: 10px; align-items: center; }}
    .dl {{ color: var(--amber); text-decoration: none; font-weight: 600; white-space: nowrap; }}
    .dl:hover {{ text-decoration: underline; }}
    .dl-raw {{ color: var(--muted); text-decoration: none; white-space: nowrap; }}
    .dl-raw:hover {{ color: var(--text); text-decoration: underline; }}
    .lightbox {{
      position: fixed;
      inset: 0;
      z-index: 100;
      background: rgba(5, 6, 8, 0.92);
      backdrop-filter: blur(10px);
      display: none;
      align-items: center;
      justify-content: center;
      padding: 24px;
    }}
    .lightbox.open {{ display: flex; }}
    .lb-inner {{
      max-width: 92vw;
      max-height: 92vh;
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 12px;
    }}
    .lb-inner img {{
      max-width: 88vw;
      max-height: 76vh;
      filter: drop-shadow(0 24px 60px rgba(0, 0, 0, 0.85));
    }}
    .lb-caption {{ text-align: center; max-width: 720px; }}
    .lb-caption strong {{ color: var(--text); display: block; font-size: 1rem; }}
    .lb-caption span {{ color: var(--muted); font-size: 0.86rem; }}
    .lb-controls {{ display: flex; flex-wrap: wrap; justify-content: center; gap: 10px; }}
    .lb-btn {{
      background: var(--surface-2);
      border: 1px solid var(--border);
      color: var(--text);
      padding: 7px 14px;
      border-radius: 999px;
      cursor: pointer;
      font-size: 0.84rem;
      font-weight: 600;
      text-decoration: none;
    }}
    .lb-btn:hover {{ border-color: var(--amber); color: var(--amber); }}
    .hidden {{ display: none !important; }}
  </style>
</head>
<body>
  <header>
    <div class="header-inner">
      <div class="brand">
        <img class="brand-icon" src="icon.png" alt="LuasWatch Icon" />
        <div>
          <h1>LuasWatch 3.0 — Framed Screenshots</h1>
          <p class="tagline">Device-framed screenshots for website &amp; marketing (plus raw PNG links for App Store Connect)</p>
        </div>
      </div>
      <div class="filters" role="tablist" aria-label="Filter screenshots by platform">
        <button class="filter-btn active" data-filter="all">All ({total_count})</button>
        <button class="filter-btn" data-filter="ios">iPhone ({platform_counts['ios']})</button>
        <button class="filter-btn" data-filter="ipad">iPad ({platform_counts['ipad']})</button>
        <button class="filter-btn" data-filter="watchos">Apple Watch ({platform_counts['watchos']})</button>
      </div>
    </div>
  </header>

  <main>
    <div class="summary-bar">
      <div class="stat"><strong>{total_count}</strong> framed PNGs</div>
      <div class="stat"><strong>iPhone Bezels</strong> Silver · Deep Blue · Cosmic Orange</div>
      <div class="stat"><strong>Watch Bezels</strong> Aluminum Rose Gold + Purple Fog · Titanium Gold + Sage Gray</div>
      <div class="stat"><strong>iPad Bezel</strong> Space Gray</div>
    </div>

    {"".join(sections_html)}
  </main>

  <div class="lightbox" id="lightbox" onclick="if(event.target===this) closeLightbox()">
    <div class="lb-inner">
      <img id="lb-img" src="" alt="" />
      <div class="lb-caption">
        <strong id="lb-title"></strong>
        <span id="lb-desc"></span>
      </div>
      <div class="lb-controls">
        <button class="lb-btn" onclick="stepLightbox(-1)">← Prev</button>
        <a class="lb-btn" id="lb-dl" href="#" download>Download Framed PNG</a>
        <a class="lb-btn" id="lb-dl-raw" href="#" download>Download Raw PNG</a>
        <button class="lb-btn" onclick="stepLightbox(1)">Next →</button>
        <button class="lb-btn" onclick="closeLightbox()">Close (Esc)</button>
      </div>
    </div>
  </div>

  <script>
    const ITEMS = {all_items_json};
    let currentIdx = 0;

    function openLightbox(index) {{
      currentIdx = index;
      renderLightbox();
      document.getElementById("lightbox").classList.add("open");
    }}
    function closeLightbox() {{
      document.getElementById("lightbox").classList.remove("open");
    }}
    function stepLightbox(delta) {{
      currentIdx = (currentIdx + delta + ITEMS.length) % ITEMS.length;
      renderLightbox();
    }}
    function renderLightbox() {{
      const it = ITEMS[currentIdx];
      document.getElementById("lb-img").src = it.src;
      document.getElementById("lb-img").alt = it.device + " - " + it.title;
      document.getElementById("lb-title").textContent = it.device + " — " + it.title + " (" + it.bezel + ")";
      document.getElementById("lb-desc").textContent = it.desc + " · Framed " + it.fw + "×" + it.fh + " px";
      document.getElementById("lb-dl").href = it.src;
      document.getElementById("lb-dl-raw").href = it.raw_src;
    }}

    document.addEventListener("keydown", (e) => {{
      const lb = document.getElementById("lightbox");
      if (!lb.classList.contains("open")) return;
      if (e.key === "Escape") closeLightbox();
      if (e.key === "ArrowRight") stepLightbox(1);
      if (e.key === "ArrowLeft") stepLightbox(-1);
    }});

    document.querySelectorAll(".filter-btn").forEach((btn) => {{
      btn.addEventListener("click", () => {{
        document.querySelectorAll(".filter-btn").forEach((b) => b.classList.remove("active"));
        btn.classList.add("active");
        const f = btn.dataset.filter;
        document.querySelectorAll(".device-section").forEach((sec) => {{
          sec.classList.toggle("hidden", f !== "all" && sec.dataset.platform !== f);
        }});
      }});
    }});
  </script>
</body>
</html>
"""

    (SS_DIR / "index.html").write_text(page)
    print(f"Generated screenshots/index.html with {total_count} framed screenshots.")


if __name__ == "__main__":
    main()
