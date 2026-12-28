#!/usr/bin/env python3
# Generate Omni Tauri app icons (rounded-square, Omni palette) as valid PNGs.
# Pure stdlib: zlib + struct. Run from repo root:  python3 apps/tools/gen-icons.py
import struct, zlib, os

def png(width, height, rgba_rows):
    def chunk(tag, data):
        c = tag + data
        return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c) & 0xFFFFFFFF)
    raw = b"".join(b"\x00" + bytes(row) for row in rgba_rows)
    return (b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9))
            + chunk(b"IEND", b""))

# Omni palette
BG_TOP = (34, 34, 38)
BG_BOT = (22, 22, 24)
ACCENT = (91, 141, 238)

def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))

def rounded_icon(size, glyph):
    """Build RGBA rows for a rounded-square icon with a simple glyph."""
    r = size * 0.22  # corner radius
    rows = []
    for y in range(size):
        row = []
        for x in range(size):
            # rounded-rect test
            cx = min(x, size - 1 - x)
            cy = min(y, size - 1 - y)
            inside = True
            if cx < r and cy < r:
                dx, dy = r - cx, r - cy
                inside = (dx * dx + dy * dy) <= r * r
            if not inside:
                row.append(0); row.append(0); row.append(0); row.append(0)
                continue
            # vertical gradient background
            col = lerp(BG_TOP, BG_BOT, y / size)
            px, py = x / size, y / size
            hit = False
            if glyph == "gear":
                # ring
                dx, dy = px - 0.5, py - 0.5
                d = (dx * dx + dy * dy) ** 0.5
                if 0.28 <= d <= 0.40:
                    # teeth: 8 spokes
                    import math
                    ang = math.atan2(dy, dx)
                    spoke = abs((ang * 8 / math.pi) % 2.0 - 1.0) < 0.35
                    if 0.36 <= d <= 0.44 and spoke:
                        hit = True
                    elif d <= 0.40:
                        hit = True
                # hub
                if d <= 0.10:
                    hit = True
            elif glyph == "chat":
                # assistant: speech bubble (disc + tail)
                import math
                dx, dy = px - 0.5, py - 0.42
                d = (dx * dx + dy * dy) ** 0.5
                if d <= 0.34:
                    hit = True
                if 0.40 <= py <= 0.62 and abs(px - 0.34) <= (py - 0.40) * 0.6:
                    hit = True
            elif glyph == "spark":
                # 4-point star (launcher)
                import math
                dx, dy = px - 0.5, py - 0.5
                ang = math.atan2(dy, dx)
                d = (dx * dx + dy * dy) ** 0.5
                w = abs(math.cos(2 * ang)) ** 8
                if d <= 0.36 * (0.35 + 0.65 * w) and d >= 0.0:
                    hit = True
                if 0.06 <= d <= 0.13:
                    hit = True
            if hit:
                row.append(ACCENT[0]); row.append(ACCENT[1]); row.append(ACCENT[2]); row.append(255)
            else:
                row.append(col[0]); row.append(col[1]); row.append(col[2]); row.append(255)
        rows.append(row)
    return png(size, size, rows)

def write(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)
    print("wrote", path)

for app, glyph in (("settings", "gear"), ("launcher", "spark"), ("../assistant", "chat")):
    base = "apps/%s/icons" % app
    write(base + "/32x32.png",       rounded_icon(32,  glyph))
    write(base + "/128x128.png",     rounded_icon(128, glyph))
    write(base + "/128x128@2x.png",  rounded_icon(256, glyph))
