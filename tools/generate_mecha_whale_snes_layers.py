#!/usr/bin/env python3
"""
Mecha Sperm Whale Boss — Authentic 16-Bit SNES Pixel-Art Multi-Layer 2.5D Generator
("Code as Clay" — inspired by patch-gg/pixelfx)

Draws genuine, crisp, hand-crafted SNES 16-bit pixel art (256x136 RGBA, zero anti-aliasing,
1px dark-ink outlines, hue-shifted 5-tone ramps, 2x2 Bayer dithering, rivets, specular rims)
directly from the 4-view orthographic model sheet, split across 17 depth-ordered transparent
PNG layers (far wingtip -> far weapons -> hull thickness slices -> center core & dorsal
turrets -> near carapace/pipes/eye -> near weapons -> near wingtip) for crisp 2.5D pseudo-3D!
"""

import json
import math
import os
import struct
import zlib
import numpy as np

# ==============================================================================
# 1. Canvas & Output Paths
# ==============================================================================
W = 256
H = 136
OUT_DIR = r"d:\Godot\Ignite-ShootingGame\Assets\MechaWhaleSNES25D"
LAYERS_DIR = os.path.join(OUT_DIR, "layers")
os.makedirs(LAYERS_DIR, exist_ok=True)


# ==============================================================================
# 2. Pure-Python Lossless Transparent RGBA PNG Writer
# ==============================================================================
def write_png_rgba(filepath, rgba_u8):
    h, w, c = rgba_u8.shape
    assert c == 4 and rgba_u8.dtype == np.uint8
    raw = np.empty((h, w * 4 + 1), dtype=np.uint8)
    raw[:, 0] = 0
    raw[:, 1:] = rgba_u8.reshape(h, w * 4)
    compressed = zlib.compress(raw.tobytes(), level=9)

    def chunk(tag, data):
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", compressed) + chunk(b"IEND", b"")
    with open(filepath, "wb") as f:
        f.write(png)


def hx(s, a=255):
    s = s.lstrip("#")
    return np.array([int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a], dtype=np.uint8)


# ==============================================================================
# 3. Authentic 16-Bit SNES Palette (Sampled Directly from Model Sheet!)
# ==============================================================================
INK = hx("#160D1E")  # Rich SNES dark plum-black outline ink

# Ramps: [0=deep shadow, 1=shadow, 2=midtone, 3=lit, 4=specular highlight]
PAL_PURPLE = [hx("#2B1934"), hx("#4D3156"), hx("#77527C"), hx("#A27BA3"), hx("#D8B8D3")]
PAL_PURP_DK = [hx("#1E1126"), hx("#362040"), hx("#56385E"), hx("#77547C"), hx("#A17BA3")]  # Far-side depth tint!
PAL_CRIMSON = [hx("#340B1A"), hx("#6E1D30"), hx("#A63448"), hx("#D45F6C"), hx("#F5A0A6")]
PAL_CRIM_DK = [hx("#240712"), hx("#4E1222"), hx("#7A2334"), hx("#A4414F"), hx("#CC727A")]
PAL_SLATE   = [hx("#161320"), hx("#2B2639"), hx("#49435B"), hx("#6E6882"), hx("#9A94B0")]
PAL_GUN     = [hx("#1C202B"), hx("#3A4152"), hx("#636D82"), hx("#96A1B8"), hx("#D4DDEC")]
PAL_GUN_DK  = [hx("#141720"), hx("#282D3B"), hx("#454D5E"), hx("#6B758A"), hx("#9BA5B8")]
PAL_COPPER  = [hx("#3C1C0A"), hx("#85491C"), hx("#CE8934"), hx("#F5C25C"), hx("#FFF2A8")]
PAL_STEEL   = [hx("#394052"), hx("#727C94"), hx("#B8C4D8"), hx("#E4ECF8"), hx("#FFFFFF")]
PAL_RED_E   = [hx("#6E0916"), hx("#C81828"), hx("#FF3B44"), hx("#FF8878"), hx("#FFF6D6")]
PAL_ORG_E   = [hx("#6E1608"), hx("#D84410"), hx("#FF9820"), hx("#FFD658"), hx("#FFFFDE")]
PAL_BORE    = [hx("#0D0A14"), hx("#161220"), hx("#221C30"), hx("#2F2840"), hx("#3E3652")]

BAYER2 = np.array([[0.0, 0.5], [0.75, 0.25]], dtype=np.float32)


# ==============================================================================
# 4. Crisp 2D SNES Pixel-Art Drawing Canvas (Zero Anti-Aliasing!)
# ==============================================================================
class PixelCanvas:
    def __init__(self, w=W, h=H):
        self.w = w
        self.h = h
        self.img = np.zeros((h, w, 4), dtype=np.uint8)

    def px(self, x, y, col):
        ix, iy = int(round(x)), int(round(y))
        if 0 <= ix < self.w and 0 <= iy < self.h:
            self.img[iy, ix] = col

    def get_alpha_mask(self):
        return self.img[:, :, 3] > 0

    def line(self, x0, y0, x1, y1, col):
        """Crisp 1px Bresenham line."""
        x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
        dx = abs(x1 - x0)
        dy = -abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            if 0 <= x0 < self.w and 0 <= y0 < self.h:
                self.img[y0, x0] = col
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def polyline(self, pts, col, closed=False):
        for i in range(len(pts) - 1):
            self.line(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], col)
        if closed and len(pts) >= 3:
            self.line(pts[-1][0], pts[-1][1], pts[0][0], pts[0][1], col)

    def poly_mask(self, pts):
        """Exact scanline rasterization of polygon into HxW bool mask."""
        n = len(pts)
        xs = np.array([p[0] for p in pts], dtype=np.float32)
        ys = np.array([p[1] for p in pts], dtype=np.float32)
        x0 = max(0, int(math.floor(xs.min())))
        x1 = min(self.w - 1, int(math.ceil(xs.max())))
        y0 = max(0, int(math.floor(ys.min())))
        y1 = min(self.h - 1, int(math.ceil(ys.max())))
        mask = np.zeros((self.h, self.w), dtype=bool)
        if x0 > x1 or y0 > y1:
            return mask
        gx = np.arange(x0, x1 + 1, dtype=np.float32)[None, :] + 0.5
        gy = np.arange(y0, y1 + 1, dtype=np.float32)[:, None] + 0.5
        inside = np.zeros(gx.shape[1:] if False else (y1 - y0 + 1, x1 - x0 + 1), dtype=bool)
        j = n - 1
        for i in range(n):
            xi, yi = xs[i], ys[i]
            xj, yj = xs[j], ys[j]
            cond = ((yi > gy) != (yj > gy)) & (gx < (xj - xi) * (gy - yi) / ((yj - yi) + 1e-9) + xi)
            inside ^= cond
            j = i
        mask[y0:y1 + 1, x0:x1 + 1] = inside
        return mask

    def shade_mask(self, mask, pal, light_dir=(-0.25, -0.96), dither=0.22,
                   outline=True, rim_hi=True, shade_bias=0.0, top_spec=True):
        """
        SNES 16-bit Pixel-Art Shading Engine for any arbitrary boolean shape mask!
        - Computes smooth vertical/directional curve gradient across the shape's bounds
        - Applies clean 2x2 Bayer dithering ONLY along tonal band borders
        - Adds crisp 1px top-left specular bevel rim highlight
        - Adds crisp 1px dark-ink outline around the exact perimeter!
        """
        if not np.any(mask):
            return
        ys, xs = np.nonzero(mask)
        y_min, y_max = float(ys.min()), float(ys.max())
        x_min, x_max = float(xs.min()), float(xs.max())
        y_span = max(1.0, y_max - y_min)
        x_span = max(1.0, x_max - x_min)

        # Normalized position inside shape [-1..+1]
        ny = (ys - y_min) / y_span  # 0 at top -> 1 at bottom
        nx = (xs - x_min) / x_span  # 0 at left -> 1 at right

        # Cylindrical/spherical SNES arcade top-left illumination curve
        # Top-lit peak at ny ~ 0.16, smooth dropoff into rich shadow at ny ~ 0.85
        curve = 1.0 - 0.82 * (ny ** 1.15) - 0.16 * nx + shade_bias
        # Slight upward bounce light on very bottom underside edge (classic Metal Slug / R-Type bounce!)
        bounce = np.where((ny > 0.88) & (y_span >= 8), 0.12, 0.0)
        val = np.clip(curve + bounce, 0.0, 1.0)

        bayer = BAYER2[ys % 2, xs % 2]
        idx = np.clip(np.floor(val * 3.55 + (bayer - 0.375) * dither).astype(np.int32), 0, 3)
        lut = np.stack(pal, axis=0)
        self.img[ys, xs] = lut[idx]

        # 1px perimeter detection
        pm = np.pad(mask, 1, mode="constant", constant_values=False)
        up_air    = (~pm[:-2, 1:-1]) & mask
        left_air  = (~pm[1:-1, :-2]) & mask
        down_air  = (~pm[2:, 1:-1]) & mask
        right_air = (~pm[1:-1, 2:]) & mask

        # Crisp 1px top-left SNES bevel highlight (1px inside the outline!)
        if rim_hi and y_span >= 4:
            # Shift up_air/left_air 1px inward so outline stays outer and bevel highlight sits right beneath it!
            inner_top = np.pad(up_air, ((1, 0), (0, 0)), mode="constant")[:-1, :] & mask
            inner_left = np.pad(left_air, ((0, 0), (1, 0)), mode="constant")[:, :-1] & mask
            self.img[inner_top | inner_left] = pal[4] if top_spec else pal[3]

        # Crisp 1px dark shadow inner rim at bottom/right
        if y_span >= 5:
            inner_bot = np.pad(down_air, ((0, 1), (0, 0)), mode="constant")[1:, :] & mask
            self.img[inner_bot] = pal[0]

        # Crisp 1px dark-ink outline!
        if outline:
            perim = up_air | down_air | left_air | right_air
            self.img[perim] = INK

    def fill_poly(self, pts, pal, outline=True, rim_hi=True, shade_bias=0.0, dither=0.22, top_spec=True):
        m = self.poly_mask(pts)
        self.shade_mask(m, pal, dither=dither, outline=outline, rim_hi=rim_hi, shade_bias=shade_bias, top_spec=top_spec)
        return m

    def fill_rect(self, x0, y0, x1, y1, pal, outline=True, rim_hi=True, shade_bias=0.0, dither=0.22, top_spec=True):
        pts = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        return self.fill_poly(pts, pal, outline=outline, rim_hi=rim_hi, shade_bias=shade_bias, dither=dither, top_spec=top_spec)

    def fill_ellipse(self, cx, cy, rx, ry, pal, outline=True, rim_hi=True, spec_dot=True, shade_bias=0.0):
        x0, x1 = max(0, int(math.floor(cx - rx - 1))), min(self.w - 1, int(math.ceil(cx + rx + 1)))
        y0, y1 = max(0, int(math.floor(cy - ry - 1))), min(self.h - 1, int(math.ceil(cy + ry + 1)))
        mask = np.zeros((self.h, self.w), dtype=bool)
        if x0 > x1 or y0 > y1:
            return mask
        gx = (np.arange(x0, x1 + 1, dtype=np.float32)[None, :] - cx) / max(rx, 0.5)
        gy = (np.arange(y0, y1 + 1, dtype=np.float32)[:, None] - cy) / max(ry, 0.5)
        sub = (gx * gx + gy * gy) <= 1.0
        mask[y0:y1 + 1, x0:x1 + 1] = sub

        if np.any(sub):
            ys, xs = np.nonzero(mask)
            # True spherical SNES shading for domes, balls & eyes!
            dx = (xs - cx) / max(rx, 0.5)
            dy = (ys - cy) / max(ry, 0.5)
            dz = np.sqrt(np.clip(1.0 - dx * dx - dy * dy, 0.0, 1.0))
            ndotl = np.clip(-0.42 * dx - 0.55 * dy + 0.72 * dz + shade_bias, 0.0, 1.0)
            bayer = BAYER2[ys % 2, xs % 2]
            idx = np.clip(np.floor(ndotl * 4.15 + (bayer - 0.375) * 0.20).astype(np.int32), 0, 4)
            lut = np.stack(pal, axis=0)
            self.img[ys, xs] = lut[idx]

            if spec_dot and rx >= 3.5 and ry >= 3.5:
                sx = int(round(cx - rx * 0.35))
                sy = int(round(cy - ry * 0.38))
                self.px(sx, sy, pal[4])
                self.px(sx + 1, sy, pal[4])
                self.px(sx, sy + 1, pal[3])

            if outline:
                pm = np.pad(mask, 1, mode="constant", constant_values=False)
                perim = mask & ((~pm[:-2, 1:-1]) | (~pm[2:, 1:-1]) | (~pm[1:-1, :-2]) | (~pm[1:-1, 2:]))
                self.img[perim] = INK
        return mask

    def barrel(self, x0, y0, x1, y1, half_thick, pal, collar_t=None, collar_pal=PAL_COPPER, muzzle_bore=True):
        """Crisp shaded SNES gun barrel with 1px ink outline, top highlight, optional copper collar & hollow bore!"""
        dx, dy = x1 - x0, y1 - y0
        L = max(1e-5, math.hypot(dx, dy))
        nx, ny = -dy / L, dx / L  # perpendicular
        ht = half_thick
        pts = [
            (x0 + nx * ht, y0 + ny * ht),
            (x1 + nx * ht, y1 + ny * ht),
            (x1 - nx * ht, y1 - ny * ht),
            (x0 - nx * ht, y0 - ny * ht),
        ]
        m = self.fill_poly(pts, pal, outline=True, rim_hi=(ht >= 1.8), dither=0.12)
        # Crisp bright metallic highlight streak along upper barrel centerline
        if ht >= 1.2:
            hx0, hy0 = x0 + nx * (ht * 0.15) * (-1 if ny > 0 else 1), y0 - ht * 0.25
            hx1, hy1 = x1 + nx * (ht * 0.15) * (-1 if ny > 0 else 1), y1 - ht * 0.25
            self.line(hx0, hy0, hx1, hy1, pal[4] if ht >= 1.8 else pal[3])
        if collar_t is not None:
            cx_ = x0 + dx * collar_t
            cy_ = y0 + dy * collar_t
            ux, uy = dx / L, dy / L
            ch = ht + 0.9
            cw = 1.4
            cpts = [
                (cx_ - ux * cw + nx * ch, cy_ - uy * cw + ny * ch),
                (cx_ + ux * cw + nx * ch, cy_ + uy * cw + ny * ch),
                (cx_ + ux * cw - nx * ch, cy_ + uy * cw - ny * ch),
                (cx_ - ux * cw - nx * ch, cy_ - uy * cw - ny * ch),
            ]
            self.fill_poly(cpts, collar_pal, outline=True, rim_hi=False, dither=0.0)
        if muzzle_bore:
            # Crisp dark hollow muzzle tip
            self.px(x1, y1, INK)
            if ht >= 1.8:
                self.px(x1, y1 - 1, PAL_BORE[0])
                self.px(x1, y1 + 1, INK)
        return m

    def pipe(self, pts, radius, pal, ribbed=True):
        """Curved SNES mechanical pipe with 1px dark outline, bright top highlight & copper rib bands!"""
        # Interpolate densely along polyline
        dense = []
        for i in range(len(pts) - 1):
            p0, p1 = pts[i], pts[i + 1]
            steps = max(2, int(math.hypot(p1[0] - p0[0], p1[1] - p0[1]) * 2))
            for s in range(steps + 1):
                u = s / steps
                dense.append((p0[0] + (p1[0] - p0[0]) * u, p0[1] + (p1[1] - p0[1]) * u))
        # Outer ink outline pass
        for px_, py_ in dense:
            for oy in range(-int(radius + 1), int(radius + 2)):
                for ox in range(-int(radius + 1), int(radius + 2)):
                    if ox * ox + oy * oy <= (radius + 0.95) ** 2:
                        self.px(px_ + ox, py_ + oy, INK)
        # Shaded core pass
        for idx, (px_, py_) in enumerate(dense):
            rib_dark = ribbed and ((idx // 4) % 2 == 1)
            for oy in range(-int(radius), int(radius) + 1):
                for ox in range(-int(radius), int(radius) + 1):
                    if ox * ox + oy * oy <= radius * radius:
                        if oy < -radius * 0.25:
                            col = pal[3] if rib_dark else pal[4]
                        elif oy > radius * 0.35:
                            col = pal[0] if rib_dark else pal[1]
                        else:
                            col = pal[1] if rib_dark else pal[2]
                        self.px(px_ + ox, py_ + oy, col)

    def rivet(self, x, y, pal=PAL_PURPLE):
        """Authentic 2-pixel SNES rivet (1px dark hole + 1px upper-left bright catchlight)."""
        self.px(x, y, pal[0])
        self.px(x, y - 1, pal[4])

    def panel_seam(self, pts, pal=PAL_PURPLE, highlight_side=(0, 1)):
        """Crisp 1px recessed panel seam + adjacent 1px catchlight bevel!"""
        hx_off, hy_off = highlight_side
        for i in range(len(pts) - 1):
            x0, y0 = pts[i]
            x1, y1 = pts[i + 1]
            self.line(x0 + hx_off, y0 + hy_off, x1 + hx_off, y1 + hy_off, pal[3])
            self.line(x0, y0, x1, y1, pal[0])

    def fang(self, x, y, pointing_down=True, w=4.4, h=6.2):
        """Crisp triangular SNES forged steel fang with sharp white core & 1px dark outline."""
        if pointing_down:
            pts = [(x - w * 0.5, y), (x + w * 0.5, y), (x - 0.3, y + h)]
        else:
            pts = [(x - w * 0.5, y), (x + w * 0.5, y), (x - 0.3, y - h)]
        m = self.poly_mask(pts)
        if not np.any(m):
            return
        # Fill bright steel core first, then 1px dark outline ONLY on side edges (keeps crisp white triangle readable!)
        ys, xs = np.nonzero(m)
        self.img[ys, xs] = PAL_STEEL[3]
        # Bright gleaming left-edge highlight
        self.img[ys, np.clip(xs - 0, 0, self.w - 1)] = np.where((xs <= x)[:, None], PAL_STEEL[4], PAL_STEEL[2])
        # Crisp 1px dark outline around the tooth triangle
        pm = np.pad(m, 1, mode="constant", constant_values=False)
        perim = m & ((~pm[1:-1, :-2]) | (~pm[1:-1, 2:]) | (~pm[2:, 1:-1] if pointing_down else ~pm[:-2, 1:-1]))
        self.img[perim] = INK
        # Gleaming white pixel tip inside outline
        tip_y = int(round(y + (h - 2.0 if pointing_down else -(h - 2.0))))
        self.px(x - 0.3, tip_y, PAL_STEEL[4])

    def missile(self, x, y, pal_body=PAL_SLATE, pal_nose=PAL_CRIMSON):
        """Crisp 16-bit guided missile with crimson warhead cone, copper ring, metallic body & tail fins."""
        # Tail fins
        self.fill_poly([(x + 12, y - 4), (x + 17, y - 4), (x + 16, y + 4), (x + 12, y + 4)], pal_nose, outline=True, rim_hi=False)
        # Body
        self.fill_rect(x + 2, y - 2, x + 15, y + 2, pal_body, outline=True, rim_hi=True, top_spec=False)
        # Copper ring
        self.line(x + 3, y - 2, x + 3, y + 2, PAL_COPPER[3])
        self.line(x + 4, y - 2, x + 4, y + 2, PAL_COPPER[2])
        # Conical crimson warhead nose pointing left
        self.fill_poly([(x - 6, y), (x + 2, y - 2.5), (x + 2, y + 2.5)], pal_nose, outline=True, rim_hi=False, shade_bias=0.2)
        self.line(x - 4, y, x + 1, y - 1, pal_nose[4])

    def booster_pod(self, x0, y0, x1, y1, r_mid, pal_case=PAL_PURPLE, pal_bell=PAL_GUN, glow=True):
        """Fluted SNES torpedo rocket thruster pod with copper collars & glowing orange afterburner!"""
        dx, dy = x1 - x0, y1 - y0
        L = max(1e-5, math.hypot(dx, dy))
        ux, uy = dx / L, dy / L
        nx, ny = -uy, ux

        def seg(t0, t1, r0, r1, pal, dither=0.18):
            ax, ay = x0 + dx * t0, y0 + dy * t0
            bx, by = x0 + dx * t1, y0 + dy * t1
            pts = [
                (ax + nx * r0, ay + ny * r0),
                (bx + nx * r1, by + ny * r1),
                (bx - nx * r1, by - ny * r1),
                (ax - nx * r0, ay - ny * r0),
            ]
            self.fill_poly(pts, pal, outline=True, rim_hi=True, dither=dither)

        # Conical front housing -> copper ring -> armored casing -> copper ring -> flared fluted nozzle bell
        seg(0.00, 0.25, r_mid * 0.45, r_mid * 0.95, PAL_SLATE)
        seg(0.24, 0.34, r_mid * 1.05, r_mid * 1.05, PAL_COPPER, dither=0.05)
        seg(0.33, 0.62, r_mid * 0.96, r_mid * 1.02, pal_case)
        seg(0.60, 0.70, r_mid * 1.08, r_mid * 1.08, PAL_COPPER, dither=0.05)
        seg(0.68, 1.00, r_mid * 0.85, r_mid * 1.28, pal_bell)
        # Fluted nozzle ridge lines
        for f in (-0.55, 0.0, 0.55):
            ax, ay = x0 + dx * 0.72 + nx * (r_mid * 0.8 * f), y0 + dy * 0.72 + ny * (r_mid * 0.8 * f)
            bx, by = x0 + dx * 0.98 + nx * (r_mid * 1.15 * f), y0 + dy * 0.98 + ny * (r_mid * 1.15 * f)
            self.line(ax, ay, bx, by, pal_bell[0])
        # Blazing orange-yellow thruster exhaust lip glow
        if glow:
            ex, ey = x1 + ux * 1.2, y1 + uy * 1.2
            self.fill_ellipse(ex, ey, 2.5, r_mid * 0.95, PAL_ORG_E, outline=False, rim_hi=False, spec_dot=False, shade_bias=0.35)
            self.fill_ellipse(ex - ux * 0.5, ey - uy * 0.5, 1.4, r_mid * 0.55, PAL_ORG_E, outline=False, rim_hi=False, spec_dot=False, shade_bias=0.85)


# ==============================================================================
# 5. Draw ALL 17 Authentic SNES 16-Bit Depth Layers (Far Side -> Center -> Near Side!)
# ==============================================================================
def draw_pectoral_fin_unit(c, ox, oy, pal_hull, pal_crim, pal_gun, pal_slate, outer_only=False, inner_only=False):
    """Draw the iconic swept armored pectoral fin + wing gun + 2 missiles + red wingtip strobe."""
    if not outer_only:
        # Mechanical shoulder joint socket seated deep into hull + armored main blade
        c.fill_ellipse(110 + ox, 84 + oy, 9.5, 6.5, pal_slate)
        c.fill_ellipse(112 + ox, 84 + oy, 4.5, 3.8, pal_gun)
        # Under-wing forward cannon + armored mounting pylon attached cleanly to wing leading edge
        c.fill_rect(118 + ox, 98 + oy, 127 + ox, 106 + oy, pal_slate)
        c.barrel(122 + ox, 104 + oy, 108 + ox, 104 + oy, 1.5, pal_gun)
        # Inner under-wing guided missile
        c.missile(127 + ox, 108 + oy, pal_slate, pal_crim)
        # Main swept pectoral fin blade (inner two-thirds with generous overlap pad for zero seam on 2.5D tilt!)
        blade_in = [
            (106 + ox, 81 + oy), (124 + ox, 81 + oy),
            (145 + ox, 104 + oy), (134 + ox, 113 + oy), (110 + ox, 92 + oy),
        ]
        c.fill_poly(blade_in, pal_hull, dither=0.18)
        # Crimson armored shoulder-wing vent block + red vent slits
        c.fill_poly([(111 + ox, 85 + oy), (121 + ox, 85 + oy), (125 + ox, 93 + oy), (115 + ox, 93 + oy)], pal_crim)
        for s_i in range(3):
            c.px(114 + s_i * 2 + ox, 88 + oy, PAL_RED_E[2])
            c.px(114 + s_i * 2 + ox, 89 + oy, PAL_RED_E[3])
        # Panel seam & rivets on blade
        c.panel_seam([(117 + ox, 84 + oy), (137 + ox, 106 + oy)], pal_hull)
        c.rivet(121 + ox, 87 + oy, pal_hull)
        c.rivet(129 + ox, 96 + oy, pal_hull)

    if not inner_only:
        # Outer under-wing guided missile
        c.missile(141 + ox, 114 + oy, pal_slate, pal_crim)
        # Outer swept pectoral wingtip (extends 6px inward under/over inner blade so 2.5D tilt NEVER shows a gap!)
        blade_out = [
            (126 + ox, 95 + oy), (140 + ox, 97 + oy),
            (158 + ox, 116 + oy), (153 + ox, 121 + oy), (144 + ox, 121 + oy), (125 + ox, 104 + oy),
        ]
        c.fill_poly(blade_out, pal_hull, dither=0.16)
        c.panel_seam([(132 + ox, 100 + oy), (151 + ox, 118 + oy)], pal_hull)
        c.rivet(143 + ox, 109 + oy, pal_hull)
        # Glowing red wingtip strobe
        c.fill_poly([(148 + ox, 117 + oy), (155 + ox, 117 + oy), (153 + ox, 120 + oy), (147 + ox, 120 + oy)], PAL_RED_E, outline=True, rim_hi=False, shade_bias=0.35)
        c.px(151 + ox, 118 + oy, PAL_RED_E[4])


def draw_shoulder_weapons(c, ox, oy, pal_crim, pal_gun, pal_slate):
    """Upper crimson shoulder dome twin cannon + lower mid-flank red-core plasma cannon + aft mini-cannon."""
    # Aft upper flank small twin AA gun
    c.fill_ellipse(152 + ox, 51 + oy, 5.5, 4.0, pal_slate)
    c.barrel(153 + ox, 49 + oy, 165 + ox, 44 + oy, 1.1, pal_crim)
    c.barrel(155 + ox, 52 + oy, 167 + ox, 47 + oy, 1.1, pal_crim)

    # Lower mid-flank twin red-core plasma cannon
    c.fill_rect(128 + ox, 57 + oy, 146 + ox, 65 + oy, pal_slate)
    c.fill_ellipse(135 + ox, 61 + oy, 4.5, 2.8, PAL_RED_E, outline=True, rim_hi=False, spec_dot=True, shade_bias=0.35)
    c.line(132 + ox, 58 + oy, 132 + ox, 64 + oy, PAL_COPPER[3])
    c.line(139 + ox, 58 + oy, 139 + ox, 64 + oy, PAL_COPPER[3])
    c.barrel(130 + ox, 59 + oy, 109 + ox, 59 + oy, 1.3, pal_crim)
    c.barrel(130 + ox, 63 + oy, 109 + ox, 63 + oy, 1.3, pal_crim)

    # Upper shoulder crimson dome twin heavy cannon (iconic model sheet landmark!)
    c.fill_ellipse(118 + ox, 46 + oy, 9.0, 8.2, pal_crim, spec_dot=True)
    c.fill_ellipse(118 + ox, 46 + oy, 4.0, 4.2, pal_slate, spec_dot=False)
    c.px(116 + ox, 42 + oy, pal_crim[4])
    c.px(117 + ox, 41 + oy, pal_crim[4])
    c.barrel(114 + ox, 42 + oy, 91 + ox, 37 + oy, 1.9, pal_crim, collar_t=0.55, collar_pal=PAL_COPPER)
    c.barrel(114 + ox, 48 + oy, 91 + ox, 44 + oy, 1.9, pal_crim, collar_t=0.55, collar_pal=PAL_COPPER)


def draw_chin_gatling(c, ox, oy, pal_gun, pal_slate, pal_copper, draw_belt=True):
    """Under-chin 6-barrel rotary gatling gun + drum + hanging curved golden brass bullet loop!"""
    # Mounting strut to lower jaw
    c.fill_rect(76 + ox, 92 + oy, 84 + ox, 100 + oy, pal_slate)
    c.line(79 + ox, 93 + oy, 79 + ox, 99 + oy, pal_gun[3])
    # Heavy receiver housing + aft drive cylinder
    c.fill_rect(73 + ox, 99 + oy, 94 + ox, 111 + oy, pal_gun)
    c.fill_rect(93 + ox, 101 + oy, 98 + ox, 109 + oy, pal_slate)
    c.rivet(76 + ox, 102 + oy, pal_gun)
    c.rivet(90 + ox, 102 + oy, pal_gun)
    # 6-barrel fluted rotary steel bundle (3 visible stacked rows + muzzle ring + 3 dark clamps!)
    for by in (101, 104, 107, 109):
        c.line(50 + ox, by + oy, 73 + ox, by + oy, INK)
    c.fill_rect(50 + ox, 101 + oy, 73 + ox, 109 + oy, PAL_STEEL, outline=True, rim_hi=True, dither=0.05)
    # Individual barrel groove dark lines
    for by in (103, 105, 107):
        c.line(51 + ox, by + oy, 72 + ox, by + oy, PAL_GUN[1])
        c.line(51 + ox, by + 1 + oy, 72 + ox, by + 1 + oy, PAL_STEEL[4])
    # 3 dark barrel clamp rings
    for cx_c in (54, 62, 69):
        c.fill_rect(cx_c + ox, 100 + oy, cx_c + 2 + ox, 110 + oy, pal_slate, outline=True, rim_hi=False)
    # Circular 6-barrel muzzle face cap on left end!
    c.fill_ellipse(50 + ox, 105 + oy, 3.2, 4.4, PAL_STEEL, outline=True, spec_dot=False)
    for k in range(6):
        ang = math.radians(k * 60.0)
        c.px(50 + ox + math.cos(ang) * 1.6, 105 + oy + math.sin(ang) * 2.4, INK)
    # Iconic drooping U-loop golden brass cartridge belt!
    if draw_belt:
        belt_pts = [
            (78 + ox, 109 + oy),
            (79 + ox, 115 + oy),
            (83 + ox, 119 + oy),
            (88 + ox, 118 + oy),
            (91 + ox, 113 + oy),
            (90 + ox, 106 + oy),
        ]
        c.pipe(belt_pts, 2.2, pal_copper, ribbed=True)


def draw_hull_silhouette_slice(c, pal, shade_bias=0.0, shrink=0.0, add_details=False):
    """Draw the massive curved sperm-whale warship hull silhouette (supports inset slices for true 3D thickness!)."""
    s = shrink
    # Smooth, iconic blunt-prow sperm-whale hull outline directly traced from SIDE VIEW model sheet!
    hull_pts = [
        (13 + s, 56), (16 + s, 43 + s), (26 + s, 35 + s), (48, 34 + s),
        (96, 33 + s), (128, 35 + s), (154, 41 + s), (178, 49 + s),
        (198, 59 + s), (214, 69 + s), (222, 75),
        (214, 83 - s), (194, 84 - s), (168, 88 - s), (144, 92 - s),
        (114, 90 - s), (92, 86 - s), (76, 80),
        (46, 80 - s * 0.5), (26 + s, 79 - s), (17 + s, 73 - s), (13 + s, 64),
    ]
    c.fill_poly(hull_pts, pal, outline=True, rim_hi=(not add_details or True), shade_bias=shade_bias, dither=0.22)

    if add_details:
        # Iconic chamfered nose forehead bevel facet (SIGNATURE sperm-whale prow look from model sheet!)
        prow_facet = [(16, 46), (29, 38), (47, 41), (42, 62), (24, 68), (15, 61)]
        c.fill_poly(prow_facet, pal, outline=False, rim_hi=True, shade_bias=0.14, dither=0.18)
        c.panel_seam([(29, 38), (47, 41), (42, 62), (24, 68)], pal)
        c.panel_seam([(16, 46), (29, 38)], pal, highlight_side=(1, 1))
        # Major curved armored plate seams along head & brow
        c.panel_seam([(47, 41), (92, 41)], pal)
        c.panel_seam([(42, 62), (69, 62), (82, 54), (94, 54)], pal)
        c.panel_seam([(92, 34), (96, 52), (91, 68), (78, 78)], pal)
        c.panel_seam([(64, 34), (66, 62)], pal)
        # Crisp 2px SNES armor rivets along plate perimeters!
        for rx, ry in [
            (22, 44), (31, 41), (43, 44), (20, 56), (37, 58), (28, 65),
            (52, 38), (61, 38), (72, 38), (86, 38), (52, 58), (62, 58),
            (74, 44), (88, 44), (86, 58), (50, 72), (61, 71),
        ]:
            c.rivet(rx, ry, pal)
        # Diagonal cooling louver vents on mid-cheek
        for g in range(3):
            c.line(54 + g * 3, 62, 57 + g * 3, 57, INK)
            c.line(55 + g * 3, 62, 58 + g * 3, 57, pal[3])


def build_17_snes_layers():
    """Construct all 17 transparent SNES 16-bit depth layers (depth -8 .. +8)."""
    layers = []  # list of (name, depth_int, PixelCanvas)

    # --- Layer 00 (depth -8): Far-Side Pectoral Fin Outer Tip & Outer Missile ---
    c = PixelCanvas()
    draw_pectoral_fin_unit(c, ox=-4, oy=-3, pal_hull=PAL_PURP_DK, pal_crim=PAL_CRIM_DK, pal_gun=PAL_GUN_DK, pal_slate=PAL_SLATE, outer_only=True)
    layers.append(("far_pectoral_outer", -8, c))

    # --- Layer 01 (depth -7): Far-Side Pectoral Fin Inner Blade & Gun ---
    c = PixelCanvas()
    draw_pectoral_fin_unit(c, ox=-4, oy=-3, pal_hull=PAL_PURP_DK, pal_crim=PAL_CRIM_DK, pal_gun=PAL_GUN_DK, pal_slate=PAL_SLATE, inner_only=True)
    layers.append(("far_pectoral_inner", -7, c))

    # --- Layer 02 (depth -6): Far-Side Shoulder Dome Cannon + Far Chin Gatling ---
    c = PixelCanvas()
    draw_shoulder_weapons(c, ox=-4, oy=-3, pal_crim=PAL_CRIM_DK, pal_gun=PAL_GUN_DK, pal_slate=PAL_SLATE)
    draw_chin_gatling(c, ox=-11, oy=-4, pal_gun=PAL_GUN_DK, pal_slate=PAL_SLATE, pal_copper=PAL_COPPER, draw_belt=False)
    layers.append(("far_weapons_and_gatling", -6, c))

    # --- Layer 03 (depth -5): Far-Side Quad Boosters + Far Smokestack + Far Nose Cannons ---
    c = PixelCanvas()
    # Far smokestack rooted deep into dorsal spine so it NEVER floats on 2.5D tilt!
    c.barrel(124, 44, 132, 20, 3.2, PAL_SLATE, collar_t=0.76, collar_pal=PAL_COPPER)
    c.px(129, 27, PAL_ORG_E[2]); c.px(130, 27, PAL_ORG_E[3])
    # Far nose cheek guns peeking forward
    c.barrel(29, 65, 13, 65, 1.3, PAL_GUN_DK)
    c.barrel(62, 45, 42, 45, 1.2, PAL_GUN_DK)
    c.barrel(62, 50, 42, 50, 1.2, PAL_GUN_DK)
    # Far upper & lower rear torpedo boosters
    c.booster_pod(182, 60, 212, 64, 5.2, PAL_PURP_DK, PAL_GUN_DK, glow=True)
    c.booster_pod(176, 82, 208, 93, 5.5, PAL_PURP_DK, PAL_GUN_DK, glow=True)
    layers.append(("far_boosters_and_stack", -5, c))

    # --- Layer 04 (depth -4): Far-Side Tail Fluke + Far Hull Outer Bevel Slice ---
    c = PixelCanvas()
    # Far-side upper swept tail fluke
    fluke_far = [(216, 75), (235, 67), (242, 68), (233, 79), (218, 80)]
    c.fill_poly(fluke_far, PAL_PURP_DK, dither=0.14)
    draw_hull_silhouette_slice(c, PAL_PURP_DK, shade_bias=-0.18, shrink=3.0, add_details=False)
    layers.append(("far_hull_and_fluke", -4, c))

    # --- Layer 05 (depth -3): Far-Mid Hull Thickness Slice ---
    c = PixelCanvas()
    draw_hull_silhouette_slice(c, PAL_PURP_DK, shade_bias=-0.08, shrink=1.5, add_details=False)
    layers.append(("far_mid_hull_slice", -3, c))

    # --- Layer 06 (depth -2): Mouth Back Shadow + Far-Side Jaw & Fangs ---
    c = PixelCanvas()
    # Deep dark mouth cavity shadow behind teeth
    c.fill_poly([(26, 77), (78, 77), (76, 89), (33, 89)], PAL_BORE, outline=True, rim_hi=False, dither=0.0)
    # Far-side tooth row (slightly darker steel behind near fangs!)
    for i in range(8):
        c.fang(33 + i * 5.2, 78, pointing_down=True, w=3.2, h=4.5)
    for i in range(7):
        c.fang(36 + i * 5.2, 87, pointing_down=False, w=3.0, h=4.2)
    layers.append(("mouth_shadow_far_teeth", -2, c))

    # --- Layer 07 (depth -1): Center-Back Hull Core + Subtle Glowing Red Throat Plasma Core ---
    c = PixelCanvas()
    draw_hull_silhouette_slice(c, PAL_PURPLE, shade_bias=-0.04, shrink=0.5, add_details=False)
    # Subtle menacing crimson-red plasma glow deep inside throat behind the steel fangs
    c.fill_ellipse(63, 82, 5.5, 2.2, PAL_RED_E, outline=False, spec_dot=False, shade_bias=-0.05)
    c.fill_ellipse(63, 82, 2.5, 1.0, PAL_RED_E, outline=False, spec_dot=False, shade_bias=0.35)
    layers.append(("center_back_core", -1, c))

    # --- Layer 08 (depth 0 — CENTER PLANE): Main Detailed Hull + ALL 3 Dorsal Turrets + Bridge + Tail Spine! ---
    c = PixelCanvas()
    draw_hull_silhouette_slice(c, PAL_PURPLE, shade_bias=0.02, shrink=0.0, add_details=True)

    # Forehead Top Crimson Bridge Housing + Glowing Red Bridge Sensor
    c.fill_poly([(27, 35), (30, 30), (44, 31), (46, 35)], PAL_CRIMSON)
    c.fill_ellipse(31, 32.5, 2.5, 1.8, PAL_RED_E, outline=True, spec_dot=True, shade_bias=0.4)

    # 1) Front Dorsal Turret (low-profile crimson turret + forward barrel)
    c.fill_rect(63, 30, 77, 34, PAL_SLATE)
    c.fill_poly([(64, 24), (75, 23), (78, 30), (63, 30)], PAL_CRIMSON)
    c.px(66, 25, PAL_CRIMSON[4]); c.px(67, 25, PAL_CRIMSON[4])
    c.barrel(65, 26.5, 49, 26.5, 1.5, PAL_GUN)

    # 2) Middle Hero Dorsal Turret (tallest peak — elevated twin heavy autocannons + turret armor!)
    c.fill_rect(95, 29, 114, 34, PAL_SLATE)
    c.fill_poly([(99, 19), (114, 20), (118, 29), (98, 29)], PAL_CRIMSON)
    # Recessed side vent strip on middle turret
    for vx in range(104, 115, 3):
        c.line(vx, 23, vx, 27, PAL_CRIMSON[0])
    c.barrel(101, 21.5, 80, 16.5, 1.7, PAL_GUN, collar_t=0.45, collar_pal=PAL_COPPER)
    c.barrel(101, 25.0, 81, 20.5, 1.7, PAL_GUN, collar_t=0.45, collar_pal=PAL_COPPER)

    # 3) Rear Domed Crimson Turret (aimed AFT-UPWARD!)
    c.fill_rect(144, 38, 162, 42, PAL_SLATE)
    c.fill_ellipse(152, 37, 8.5, 6.2, PAL_CRIMSON, spec_dot=True)
    c.barrel(158, 35, 174, 31, 1.4, PAL_GUN)
    c.barrel(158, 38, 174, 34, 1.4, PAL_GUN)

    # 4) Secondary Rear Spine Mini-Turret
    c.fill_ellipse(177, 48, 4.5, 3.2, PAL_CRIMSON, spec_dot=True)
    c.barrel(180, 47, 191, 44, 1.0, PAL_GUN)

    # Segmented Tail Peduncle Spine
    tail_spine = [(202, 69), (222, 74), (225, 79), (218, 84), (200, 81)]
    c.fill_poly(tail_spine, PAL_PURPLE)
    for tx in (207, 213, 219):
        c.line(tx, 71, tx - 1, 82, INK)
        c.line(tx + 1, 71, tx, 82, PAL_PURPLE[4])
    layers.append(("center_hull_dorsal_turrets", 0, c))

    # --- Layer 09 (depth +1): Near-Side Armored Lower Jaw + Gleaming White Interlocking Fangs! ---
    c = PixelCanvas()
    # Lower Jaw curved armored mandible
    jaw_pts = [
        (33, 85), (48, 86), (65, 84), (76, 79), (83, 82),
        (81, 91), (66, 94), (44, 95), (34, 91),
    ]
    c.fill_poly(jaw_pts, PAL_PURPLE, dither=0.16)
    c.panel_seam([(40, 91), (65, 90), (74, 85)], PAL_PURPLE)
    c.rivet(46, 92, PAL_PURPLE); c.rivet(58, 92, PAL_PURPLE)
    # Chunky crimson-ringed mechanical jaw hinge pivot!
    c.fill_ellipse(76, 88, 4.5, 4.5, PAL_CRIMSON, spec_dot=True)
    c.fill_ellipse(76, 88, 2.0, 2.0, PAL_GUN, spec_dot=False)
    # Gleaming Near-Side Steel Fangs (9 upper + 8 lower crisp triangular white fangs!)
    for i in range(9):
        tx = 30.0 + i * 4.8
        ty = 77.5 - (0.3 * i if i > 5 else 0.0)
        c.fang(tx, ty, pointing_down=True, w=4.4, h=6.4 if i < 6 else 5.2)
    for i in range(8):
        tx = 32.5 + i * 4.8
        ty = 87.5 - (0.4 * (i - 4) if i > 4 else 0.0)
        c.fang(tx, ty, pointing_down=False, w=4.2, h=5.8 if i < 5 else 4.8)
    layers.append(("near_jaw_and_fangs", 1, c))

    # --- Layer 10 (depth +2): Swept Overlapping Carapace Ribs + Exposed Mechanical Engine Bay & Copper Pipes! ---
    c = PixelCanvas()
    # Upper neck vertical radiator louver recess (x=96..110, y=52..60)
    c.fill_rect(96, 52, 111, 60, PAL_SLATE)
    for lx in range(98, 110, 2):
        c.line(lx, 53, lx, 59, PAL_GUN[3])
        c.line(lx + 1, 53, lx + 1, 59, INK)

    # Exposed Dark Mechanical Engine Bay under Mid-Torso (x=90..146, y=70..91)
    bay_pts = [(90, 74), (112, 70), (144, 71), (147, 87), (120, 91), (92, 87)]
    c.fill_poly(bay_pts, PAL_SLATE, dither=0.14)
    # Internal mechanical pistons & hoses!
    c.pipe([(92, 82), (105, 76), (124, 77), (142, 74)], 2.0, PAL_COPPER, ribbed=True)
    c.pipe([(96, 86), (116, 82), (138, 82), (145, 78)], 1.8, PAL_GUN, ribbed=True)
    c.pipe([(108, 88), (128, 86), (144, 86)], 1.5, PAL_COPPER, ribbed=True)
    # Ribbed silver hydraulic actuator near pectoral root
    c.barrel(95, 77, 111, 82, 2.2, PAL_STEEL)

    # Swept-Back Curved Overlapping Carapace Plates (iconic rear torso armor plates from model sheet!)
    rib_polys = [
        [(144, 65), (158, 63), (164, 74), (160, 88), (147, 89), (150, 76)],
        [(160, 62), (173, 60), (178, 71), (173, 85), (162, 86), (166, 73)],
        [(175, 60), (186, 61), (190, 71), (185, 81), (175, 82), (179, 71)],
        [(188, 63), (198, 65), (201, 74), (196, 81), (188, 81), (191, 72)],
    ]
    for rp in rib_polys:
        c.fill_poly(rp, PAL_PURPLE, dither=0.15)
        # Crimson recessed edge accent on leading groove (matches model sheet red rib trim!)
        c.line(rp[0][0] + 1, rp[0][1] + 2, rp[5][0] + 1, rp[5][1], PAL_CRIMSON[2])
        c.rivet((rp[0][0] + rp[1][0]) // 2, rp[0][1] + 4, PAL_PURPLE)
    layers.append(("near_carapace_and_pipes", 2, c))

    # --- Layer 11 (depth +3): Fierce Glowing Red Mechanical Eye + Heavy Brow + Near Tail Fluke! ---
    c = PixelCanvas()
    # Fierce Red Eye Socket + Glowing Orb Eye + White-Hot Pupil!
    c.fill_poly([(68, 65), (82, 62), (84, 69), (72, 71)], PAL_SLATE, outline=True, rim_hi=False)
    c.fill_ellipse(76, 66.5, 4.6, 2.6, PAL_RED_E, outline=True, spec_dot=False, shade_bias=0.35)
    c.fill_ellipse(75.5, 66.5, 2.2, 1.3, PAL_RED_E, outline=False, spec_dot=False, shade_bias=0.95)
    c.px(75, 66, PAL_STEEL[4])  # Piercing white-hot pixel pupil!
    # Angry overhanging purple + crimson brow plate
    c.fill_poly([(65, 65), (84, 60), (86, 63), (68, 67)], PAL_PURPLE, dither=0.05)
    c.line(68, 66, 83, 62, PAL_CRIMSON[3])

    # Near-side long sweeping lower crescent whale tail fluke!
    fluke_near = [(214, 79), (226, 78), (247, 99), (245, 104), (233, 103), (218, 89)]
    c.fill_poly(fluke_near, PAL_PURPLE, dither=0.14)
    c.panel_seam([(221, 82), (241, 100)], PAL_PURPLE)
    c.rivet(228, 87, PAL_PURPLE)
    layers.append(("near_eye_and_tail_fluke", 3, c))

    # --- Layer 12 (depth +4): Near-Side Quad Boosters + Near Smokestack + Near Nose Cheek Guns! ---
    c = PixelCanvas()
    # Near smokestack rooted deep into hull back so it NEVER detaches during 2.5D tilt!
    c.barrel(130, 45, 139, 22, 3.4, PAL_SLATE, collar_t=0.76, collar_pal=PAL_COPPER)
    c.fill_rect(134, 29, 136, 33, PAL_ORG_E, outline=False, rim_hi=False, shade_bias=0.45)
    c.px(135, 30, PAL_ORG_E[4])

    # Nose Lower-Cheek Crimson Ball-Turret & Forward Barrel!
    c.fill_ellipse(34, 67, 5.2, 4.6, PAL_CRIMSON, spec_dot=True)
    c.barrel(31, 67, 15, 67, 1.5, PAL_GUN)

    # Upper Cheek Twin Crimson-Mounted Cannons!
    c.fill_rect(64, 43, 77, 48, PAL_CRIMSON)
    c.fill_rect(64, 49, 77, 54, PAL_CRIMSON)
    c.barrel(65, 45.5, 45, 45.5, 1.4, PAL_GUN)
    c.barrel(65, 51.5, 45, 51.5, 1.4, PAL_GUN)

    # Near Upper & Lower Rear Torpedo Boosters (fluted bells + copper collars + blazing orange glow!)
    c.booster_pod(185, 62, 215, 67, 5.4, PAL_PURPLE, PAL_GUN, glow=True)
    c.booster_pod(174, 83, 207, 96, 6.2, PAL_PURPLE, PAL_GUN, glow=True)
    layers.append(("near_boosters_nose_stack", 4, c))

    # --- Layer 13 (depth +5): Near-Side Under-Chin 6-Barrel Gatling + Hanging Golden Brass Bullet Loop! ---
    c = PixelCanvas()
    draw_chin_gatling(c, ox=0, oy=0, pal_gun=PAL_GUN, pal_slate=PAL_SLATE, pal_copper=PAL_COPPER, draw_belt=True)
    layers.append(("near_chin_gatling", 5, c))

    # --- Layer 14 (depth +6): Near-Side Shoulder Crimson Dome Twin Cannon + Lower Plasma Cannon! ---
    c = PixelCanvas()
    draw_shoulder_weapons(c, ox=0, oy=0, pal_crim=PAL_CRIMSON, pal_gun=PAL_GUN, pal_slate=PAL_SLATE)
    layers.append(("near_shoulder_cannons", 6, c))

    # --- Layer 15 (depth +7): Near-Side Pectoral Fin Inner Armored Blade + Wing Gun + Inner Missile! ---
    c = PixelCanvas()
    draw_pectoral_fin_unit(c, ox=0, oy=0, pal_hull=PAL_PURPLE, pal_crim=PAL_CRIMSON, pal_gun=PAL_GUN, pal_slate=PAL_SLATE, inner_only=True)
    layers.append(("near_pectoral_inner", 7, c))

    # --- Layer 16 (depth +8): Near-Side Pectoral Fin Outer Wingtip + Outer Missile + Red Strobe! ---
    c = PixelCanvas()
    draw_pectoral_fin_unit(c, ox=0, oy=0, pal_hull=PAL_PURPLE, pal_crim=PAL_CRIMSON, pal_gun=PAL_GUN, pal_slate=PAL_SLATE, outer_only=True)
    layers.append(("near_pectoral_outer", 8, c))

    return layers


# ==============================================================================
# 6. Multi-Layer 2.5D Stacking Composer (Stacks the 17 Transparent SNES PNGs!)
# ==============================================================================
def stack_25d_layers(layers, tilt_x=0.0, tilt_y=0.0, pad=28):
    """
    Composite all 17 transparent SNES pixel-art layers back-to-front with 2.5D depth parallax!
    `tilt_x`, `tilt_y` = pixels shifted per unit depth (-8..+8):
      - (0, 0)         -> Exact crisp SNES 16-bit SIDE VIEW!
      - (+1.8, -1.0)   -> Dramatic 3/4 Front-Upper Pseudo-3D (far wing, cannons & boosters emerge!)
      - (-1.8, +1.0)   -> Dramatic 3/4 Rear-Lower Pseudo-3D!
    """
    cw, ch = W + pad * 2, H + pad * 2
    out = np.zeros((ch, cw, 4), dtype=np.uint8)
    for _, depth, canvas in layers:
        dx = int(round(depth * tilt_x))
        dy = int(round(depth * tilt_y))
        ox = pad + dx
        oy = pad + dy
        img = canvas.img
        sx0, sy0 = max(0, -ox), max(0, -oy)
        dx0, dy0 = max(0, ox), max(0, oy)
        bw = min(W - sx0, cw - dx0)
        bh = min(H - sy0, ch - dy0)
        if bw <= 0 or bh <= 0:
            continue
        sub = img[sy0:sy0 + bh, sx0:sx0 + bw]
        dst = out[dy0:dy0 + bh, dx0:dx0 + bw]
        m = sub[:, :, 3] > 0
        dst[m] = sub[m]
    return out


def upscale_nearest(img, k):
    return np.repeat(np.repeat(img, k, axis=0), k, axis=1)


def blit_centered(canvas, img, x0, y0, box_w, box_h):
    ih, iw = img.shape[:2]
    ox = x0 + (box_w - iw) // 2
    oy = y0 + (box_h - ih) // 2
    sx0, sy0 = max(0, -ox), max(0, -oy)
    dx0, dy0 = max(0, ox), max(0, oy)
    bw = min(iw - sx0, canvas.shape[1] - dx0)
    bh = min(ih - sy0, canvas.shape[0] - dy0)
    if bw <= 0 or bh <= 0:
        return
    sub = img[sy0:sy0 + bh, sx0:sx0 + bw]
    dst = canvas[dy0:dy0 + bh, dx0:dx0 + bw]
    m = sub[:, :, 3] > 0
    dst[m] = sub[m]


# ==============================================================================
# 7. Main Pipeline — Export 17 Transparent SNES Layers, Strip, JSON & Previews!
# ==============================================================================
def main():
    print("1/3 Drawing 17 authentic 16-bit SNES pixel-art depth layers (256x136 RGBA)...")
    layers = build_17_snes_layers()
    num_layers = len(layers)

    # Clean old layers & save all 17 individual transparent RGBA PNGs
    for old in os.listdir(LAYERS_DIR):
        if old.endswith(".png"):
            os.remove(os.path.join(LAYERS_DIR, old))

    layer_meta = []
    strip = np.zeros((H, W * num_layers, 4), dtype=np.uint8)
    for i, (lname, depth, canvas) in enumerate(layers):
        fname = f"layer_{i:02d}_{lname}.png"
        fpath = os.path.join(LAYERS_DIR, fname)
        write_png_rgba(fpath, canvas.img)
        strip[:, i * W:(i + 1) * W, :] = canvas.img
        layer_meta.append({"index": i, "name": lname, "depth": depth, "file": f"layers/{fname}"})

    strip_path = os.path.join(OUT_DIR, "mecha_whale_snes_17layers_strip.png")
    write_png_rgba(strip_path, strip)

    meta = {
        "name": "MechaSpermWhaleBoss_SNES_25D",
        "style": "16-bit SNES Arcade Pixel Art — 17-Layer Depth-Stacked Pseudo-3D",
        "generator": "tools/generate_mecha_whale_snes_layers.py",
        "frame_size": {"w": W, "h": H},
        "layer_count": num_layers,
        "strip_file": "mecha_whale_snes_17layers_strip.png",
        "transparent": True,
        "filter": "nearest",
        "layers": layer_meta,
    }
    meta_path = os.path.join(OUT_DIR, "mecha_whale_snes_25d.json")
    with open(meta_path, "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=2, ensure_ascii=False)

    print("2/3 Rendering crisp transparent SNES composite (1x & 3x) + 17-layer exploded grid...")
    flat_1x = stack_25d_layers(layers, tilt_x=0.0, tilt_y=0.0, pad=8)
    write_png_rgba(os.path.join(OUT_DIR, "mecha_whale_snes_side_1x.png"), flat_1x)
    write_png_rgba(os.path.join(OUT_DIR, "mecha_whale_snes_side_3x.png"), upscale_nearest(flat_1x, 3))

    hero_25d_1x = stack_25d_layers(layers, tilt_x=1.5, tilt_y=-1.0, pad=20)
    write_png_rgba(os.path.join(OUT_DIR, "mecha_whale_snes_25d_hero_1x.png"), hero_25d_1x)
    write_png_rgba(os.path.join(OUT_DIR, "mecha_whale_snes_25d_hero_3x.png"), upscale_nearest(hero_25d_1x, 3))

    # 17-layer contact grid (5 cols x 4 rows, transparent checkerboard!)
    cols, rows = 5, 4
    grid = np.zeros((rows * H, cols * W, 4), dtype=np.uint8)
    gy, gx = np.mgrid[0:rows * H, 0:cols * W]
    chk = (((gx // 8) + (gy // 8)) % 2 == 0)
    grid[chk] = (26, 30, 42, 255)
    grid[~chk] = (20, 24, 34, 255)
    for i, (_, _, canvas) in enumerate(layers):
        r, c_i = divmod(i, cols)
        sub = canvas.img
        m = sub[:, :, 3] > 0
        grid[r * H:(r + 1) * H, c_i * W:(c_i + 1) * W][m] = sub[m]
    write_png_rgba(os.path.join(OUT_DIR, "preview_17_snes_layers_grid.png"), grid)

    print("3/3 Rendering 3x3 Pseudo-3D Parallax Tilt Matrix (proving 17-layer 2.5D depth!)...")
    tilts = [
        (-1.6, -1.1), ( 0.0, -1.1), (+1.6, -1.1),
        (-1.6,  0.0), ( 0.0,  0.0), (+1.6,  0.0),
        (-1.6, +1.1), ( 0.0, +1.1), (+1.6, +1.1),
    ]
    cell_w, cell_h = (W + 40) * 2, (H + 40) * 2
    mat_img = np.zeros((3 * cell_h, 3 * cell_w, 4), dtype=np.uint8)
    mat_img[:, :, :3] = (18, 22, 32)
    mat_img[:, :, 3] = 255
    for idx, (tx, ty) in enumerate(tilts):
        r, c_i = divmod(idx, 3)
        shot = stack_25d_layers(layers, tilt_x=tx, tilt_y=ty, pad=20)
        blit_centered(mat_img, upscale_nearest(shot, 2), c_i * cell_w, r * cell_h, cell_w, cell_h)
    write_png_rgba(os.path.join(OUT_DIR, "preview_snes_25d_tilt_matrix.png"), mat_img)

    print("DONE! Saved authentic SNES 16-bit 17-layer 2.5D assets to:", OUT_DIR)


if __name__ == "__main__":
    main()
