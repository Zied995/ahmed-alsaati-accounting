import math
import os
import struct
import zlib

OUT_DIR = r"C:\Users\Zied Aead\.gemini\antigravity\scratch\ahmed-alsaati-accounting\web_pwa\icons"
os.makedirs(OUT_DIR, exist_ok=True)


def write_png(path, width, height, rgba_bytes):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)
        raw.extend(rgba_bytes[y * stride : (y + 1) * stride])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def clamp(v, lo=0.0, hi=255.0):
    return lo if v < lo else (hi if v > hi else v)


def blend(bg, fg, alpha):
    a = max(0.0, min(1.0, alpha))
    return (
        bg[0] * (1.0 - a) + fg[0] * a,
        bg[1] * (1.0 - a) + fg[1] * a,
        bg[2] * (1.0 - a) + fg[2] * a,
    )


def render_icon(size, maskable=False):
    buf = bytearray(size * size * 4)
    cx = (size - 1) / 2.0
    cy = (size - 1) / 2.0
    scale = 0.78 if maskable else 0.90

    gold_hi = (244, 208, 122)
    gold_mid = (212, 165, 69)
    emerald_glow = (16, 185, 129)

    for y in range(size):
        ny = (y - cy) / (size * 0.5)
        for x in range(size):
            nx = (x - cx) / (size * 0.5)
            # Rounded square mask for non-maskable icons
            r_box = 0.42
            ax = abs(nx) - (1.0 - r_box)
            ay = abs(ny) - (1.0 - r_box)
            sd_box = math.hypot(max(ax, 0.0), max(ay, 0.0)) + min(max(ax, ay), 0.0) - r_box

            if not maskable and sd_box > 0.02:
                idx = (y * size + x) * 4
                buf[idx : idx + 4] = b"\x00\x00\x00\x00"
                continue

            # Rich emerald radial gradient background
            dist = math.hypot(nx * 0.95, (ny + 0.25) * 0.95)
            t = max(0.0, min(1.0, dist / 1.35))
            bg = (
                15 * (1 - t) + 6 * t,
                74 * (1 - t) + 27 * t,
                54 * (1 - t) + 20 * t,
            )
            # Subtle radial sheen
            sheen = max(0.0, 1.0 - math.hypot(nx + 0.25, ny + 0.45) / 0.95) ** 2
            bg = blend(bg, (32, 150, 108), sheen * 0.35)

            # Work in scaled coordinates for emblem
            ux = nx / scale
            uy = ny / scale
            r = math.hypot(ux, uy)
            ang = math.atan2(uy, ux)

            # Subtle outer bezel ring (watchmaker motif for الساعاتي)
            outer_ring = abs(r - 0.72)
            if outer_ring < 0.045:
                a = clamp((0.045 - outer_ring) / 0.015, 0.0, 1.0)
                col = blend(gold_mid, gold_hi, max(0.0, -uy * 0.6 + 0.5))
                bg = blend(bg, col, a)

            # 12 precision tick marks around dial (12, 3, 6, 9 cardinal)
            sector = (ang + math.pi) / (2.0 * math.pi) * 12.0
            dist_tick = abs(sector - round(sector))
            is_cardinal = int(round(sector)) % 3 == 0
            tick_r_in = 0.53 if is_cardinal else 0.58
            tick_w = 0.048 if is_cardinal else 0.028
            if tick_r_in <= r <= 0.65 and dist_tick < tick_w:
                a = clamp((tick_w - dist_tick) / 0.012, 0.0, 1.0)
                bg = blend(bg, gold_hi if is_cardinal else gold_mid, a * (0.95 if is_cardinal else 0.72))

            # Subtle inner ring
            inner_ring = abs(r - 0.46)
            if inner_ring < 0.014:
                a = clamp((0.014 - inner_ring) / 0.008, 0.0, 1.0)
                bg = blend(bg, emerald_glow, a * 0.55)

            # Stylized diamond / coin balance core + rising ledger bars
            # Three crisp gold/emerald bars inside the dial representing accounting ledger
            bars = [
                (-0.20, -0.02, 0.08, 0.24, emerald_glow),
                (0.0, -0.16, 0.08, 0.38, gold_hi),
                (0.20, -0.09, 0.08, 0.31, gold_mid),
            ]
            for bx, by_top, bw, bh, bcol in bars:
                dx = abs(ux - bx) - bw * 0.5
                dy_top = by_top - uy
                dy_bot = uy - (by_top + bh)
                dy = max(dy_top, dy_bot)
                sd = max(dx, dy)
                if sd < 0.025:
                    a = clamp((0.025 - sd) / 0.018, 0.0, 1.0)
                    # Rounded bar corner soften
                    if abs(ux - bx) <= bw * 0.5 + 0.02 and by_top - 0.02 <= uy <= by_top + bh + 0.02:
                        bg = blend(bg, bcol, a)

            # Base horizontal ledger line beneath bars
            if abs(uy - 0.26) < 0.022 and abs(ux) < 0.32:
                a = clamp((0.022 - abs(uy - 0.26)) / 0.010, 0.0, 1.0)
                bg = blend(bg, gold_hi, a * 0.92)

            # Outer subtle gold hairline frame on icon edge
            if not maskable:
                edge_alpha = clamp((0.02 - sd_box) / 0.02, 0.0, 1.0)
                border_band = abs(sd_box + 0.03)
                if border_band < 0.012:
                    bg = blend(bg, gold_mid, clamp((0.012 - border_band) / 0.008, 0.0, 1.0) * 0.45)
            else:
                edge_alpha = 1.0

            idx = (y * size + x) * 4
            buf[idx] = int(clamp(bg[0]))
            buf[idx + 1] = int(clamp(bg[1]))
            buf[idx + 2] = int(clamp(bg[2]))
            buf[idx + 3] = int(clamp(edge_alpha * 255.0))

    return bytes(buf)


specs = [
    ("icon-192.png", 192, False),
    ("icon-512.png", 512, False),
    ("icon-maskable-512.png", 512, True),
    ("apple-touch-icon.png", 180, True),
]
for name, sz, maskable in specs:
    path = os.path.join(OUT_DIR, name)
    write_png(path, sz, sz, render_icon(sz, maskable))
    print(f"Generated {name} ({sz}x{sz})")
