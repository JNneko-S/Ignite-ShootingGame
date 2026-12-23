#!/usr/bin/env python3
"""
Mecha Sperm Whale Boss — Pure-Python Procedural Pixel-Art Sprite Stacker ("Code as Clay")
Inspired by patch-gg/pixelfx & classic 16-bit SNES arcade STG / Sprite Stacking (2.5D).

Generates:
  1. 56 individual transparent RGBA pixel-art slice PNGs (layers/layer_00.png .. layer_55.png)
  2. Combined horizontal sprite-stack strip PNG (mecha_whale_stack_strip.png) + JSON metadata
  3. True stacked pseudo-3D turntable previews (rotating & stacking the actual transparent PNGs!)
  4. 4-view orthographic pixel-art sheet (SIDE / TOP / FRONT / REAR) + 56-layer contact grid
"""

import json
import math
import os
import struct
import zlib
import numpy as np

# ==============================================================================
# 1. Grid & Output Config (160 x 96 x 56 crisp 1px voxels -> 56 transparent PNG layers!)
# ==============================================================================
W = 160       # Length: Nose (-X, left) -> Tail (+X, right)
H = 96        # Width:  Left wingtip -> Right wingtip (exact mirror at CY = 47.5)
D = 54        # Height: 54 horizontal sprite-stack layers (z = 0 bottom .. z = 53 top)
CY = (H - 1) * 0.5  # 47.5 -> perfect pixel symmetry!

OUT_DIR = r"d:\Godot\Ignite-ShootingGame\Assets\MechaWhaleStack"
LAYERS_DIR = os.path.join(OUT_DIR, "layers")
os.makedirs(LAYERS_DIR, exist_ok=True)

# ==============================================================================
# 2. Pure-Python Lossless RGBA PNG Writer (zero external deps beyond NumPy!)
# ==============================================================================
def write_png_rgba(filepath, rgba_u8):
    """Write HxWx4 uint8 array as a crisp, lossless, transparent RGBA PNG."""
    h, w, c = rgba_u8.shape
    assert c == 4 and rgba_u8.dtype == np.uint8
    raw = np.empty((h, w * 4 + 1), dtype=np.uint8)
    raw[:, 0] = 0  # PNG filter type 0 (None)
    raw[:, 1:] = rgba_u8.reshape(h, w * 4)
    compressed = zlib.compress(raw.tobytes(), level=9)

    def chunk(tag, data):
        return (
            struct.pack(">I", len(data))
            + tag
            + data
            + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)  # 8-bit RGBA
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", compressed) + chunk(b"IEND", b"")
    with open(filepath, "wb") as f:
        f.write(png)


def hex_rgba(h_str, a=255):
    h_str = h_str.lstrip("#")
    return np.array([int(h_str[0:2], 16), int(h_str[2:4], 16), int(h_str[4:6], 16), a], dtype=np.uint8)


# ==============================================================================
# 3. 16-Bit SNES Limited Palette (Hue-Shifted Ramps Sampled from 4-View Sheet)
# ==============================================================================
M_EMPTY   = 0
M_PURPLE  = 1   # Main purple-iron warship armor
M_SLATE   = 2   # Dark slate frame, carapace grooves, sockets, vents
M_CRIMSON = 3   # Deep crimson turret & dome armor
M_GUN     = 4   # Cold steel gunmetal barrels & mechanical skeleton
M_COPPER  = 5   # Copper pipes & gleaming brass bullet belt
M_STEEL   = 6   # Bright forged steel fangs & rotary muzzle rings
M_HAZARD  = 7   # Jaw yellow/black hazard trim
M_RED_E   = 8   # Emissive red eyes, sensors, mouth core, wingtip strobes
M_ORG_E   = 9   # Emissive orange-yellow quad afterburners & vents
M_BORE    = 10  # Deep dark gun barrel bore cavity (unlit dark interior)

# Each ramp: [ink_outline/deepest, shadow, mid, lit, highlight]
PALETTE_RAMPS = {
    M_PURPLE:  [hex_rgba("#1A1021"), hex_rgba("#3D2745"), hex_rgba("#6A4970"), hex_rgba("#946F96"), hex_rgba("#CCA9C8")],
    M_SLATE:   [hex_rgba("#110F18"), hex_rgba("#242032"), hex_rgba("#3F3A52"), hex_rgba("#625C78"), hex_rgba("#88829E")],
    M_CRIMSON: [hex_rgba("#260812"), hex_rgba("#621828"), hex_rgba("#9E2F40"), hex_rgba("#D65966"), hex_rgba("#F5969B")],
    M_GUN:     [hex_rgba("#11141C"), hex_rgba("#2B303E"), hex_rgba("#50586B"), hex_rgba("#828CA3"), hex_rgba("#C2CCE0")],
    M_COPPER:  [hex_rgba("#2D1508"), hex_rgba("#7A4317"), hex_rgba("#C98330"), hex_rgba("#F2BF60"), hex_rgba("#FFF0A6")],
    M_STEEL:   [hex_rgba("#1E2230"), hex_rgba("#5A6378"), hex_rgba("#A6B2C9"), hex_rgba("#DCE4F2"), hex_rgba("#FFFFFF")],
    M_HAZARD:  [hex_rgba("#141418"), hex_rgba("#141418"), hex_rgba("#D48E18"), hex_rgba("#F8C83E"), hex_rgba("#FFF094")],
    M_RED_E:   [hex_rgba("#7A0A14"), hex_rgba("#C81424"), hex_rgba("#FF2E3B"), hex_rgba("#FF7A70"), hex_rgba("#FFF2CC")],
    M_ORG_E:   [hex_rgba("#7C1608"), hex_rgba("#DF4210"), hex_rgba("#FF981E"), hex_rgba("#FFD85C"), hex_rgba("#FFFFE0")],
    M_BORE:    [hex_rgba("#0B0A10"), hex_rgba("#12111A"), hex_rgba("#181622"), hex_rgba("#222030"), hex_rgba("#2A2838")],
}
INK_OUTLINE = hex_rgba("#160D1D")
BAYER2 = np.array([
    [0.0, 0.5],
    [0.75, 0.25],
], dtype=np.float32)

# 3D Voxel Grids: mat[z, y, x] and shade_bias[z, y, x] (for rivets, seams, stripes, glow core!)
mat = np.zeros((D, H, W), dtype=np.uint8)
bias = np.zeros((D, H, W), dtype=np.float32)  # -1..+1 local pixel-art detail offset

# Precomputed coordinate grids for fast vectorized NumPy stamping
ZZ, YY, XX = np.ogrid[0:D, 0:H, 0:W]


# ==============================================================================
# 4. Vectorized 3D Pixel-Art Sculpting Primitives ("Code as Clay")
# ==============================================================================
def clamp_box(x0, x1, y0, y1, z0, z1):
    ix0, ix1 = max(0, int(math.floor(x0))), min(W, int(math.ceil(x1)) + 1)
    iy0, iy1 = max(0, int(math.floor(y0))), min(H, int(math.ceil(y1)) + 1)
    iz0, iz1 = max(0, int(math.floor(z0))), min(D, int(math.ceil(z1)) + 1)
    return ix0, ix1, iy0, iy1, iz0, iz1


def stamp_box(x0, x1, y0, y1, z0, z1, m, b=0.0, mirror_y=False):
    def _do(ya, yb):
        ix0, ix1, iy0, iy1, iz0, iz1 = clamp_box(x0, x1, ya, yb, z0, z1)
        if ix0 >= ix1 or iy0 >= iy1 or iz0 >= iz1:
            return
        mat[iz0:iz1, iy0:iy1, ix0:ix1] = m
        bias[iz0:iz1, iy0:iy1, ix0:ix1] = b

    _do(y0, y1)
    if mirror_y:
        _do(2 * CY - y1, 2 * CY - y0)


def stamp_ellipsoid(cx, cy, cz, rx, ry, rz, m, b=0.0, mirror_y=False, z_min=None):
    def _do(c_y):
        ix0, ix1, iy0, iy1, iz0, iz1 = clamp_box(cx - rx, cx + rx, c_y - ry, c_y + ry, cz - rz, cz + rz)
        if z_min is not None:
            iz0 = max(iz0, int(math.floor(z_min)))
        if ix0 >= ix1 or iy0 >= iy1 or iz0 >= iz1:
            return
        gx = (np.arange(ix0, ix1, dtype=np.float32) - cx) / max(rx, 1e-4)
        gy = (np.arange(iy0, iy1, dtype=np.float32) - c_y) / max(ry, 1e-4)
        gz = (np.arange(iz0, iz1, dtype=np.float32) - cz) / max(rz, 1e-4)
        dist2 = gz[:, None, None] ** 2 + gy[None, :, None] ** 2 + gx[None, None, :] ** 2
        mask = dist2 <= 1.0
        sub_m = mat[iz0:iz1, iy0:iy1, ix0:ix1]
        sub_b = bias[iz0:iz1, iy0:iy1, ix0:ix1]
        sub_m[mask] = m
        sub_b[mask] = b

    _do(cy)
    if mirror_y:
        _do(2 * CY - cy)


def stamp_capsule(p0, p1, r0, r1, m, b=0.0, mirror_y=False, hollow_r=0.0, bore_m=M_BORE, bore_frac=0.35):
    """Tapered cylinder/tube from p0=(x,y,z) to p1=(x,y,z) with optional hollow gun/exhaust muzzle bore!"""
    def _do(a, c):
        ax, ay, az = a
        cx_, cy_, cz = c
        rmax = max(r0, r1) + 1.0
        ix0, ix1, iy0, iy1, iz0, iz1 = clamp_box(
            min(ax, cx_) - rmax, max(ax, cx_) + rmax,
            min(ay, cy_) - rmax, max(ay, cy_) + rmax,
            min(az, cz) - rmax, max(az, cz) + rmax,
        )
        if ix0 >= ix1 or iy0 >= iy1 or iz0 >= iz1:
            return
        vx, vy, vz = cx_ - ax, cy_ - ay, cz - az
        l2 = vx * vx + vy * vy + vz * vz
        if l2 < 1e-6:
            return
        gx = np.arange(ix0, ix1, dtype=np.float32) - ax
        gy = np.arange(iy0, iy1, dtype=np.float32) - ay
        gz = np.arange(iz0, iz1, dtype=np.float32) - az
        t = (gx[None, None, :] * vx + gy[None, :, None] * vy + gz[:, None, None] * vz) / l2
        in_len = (t >= 0.0) & (t <= 1.0)
        tc = np.clip(t, 0.0, 1.0)
        dx = gx[None, None, :] - tc * vx
        dy = gy[None, :, None] - tc * vy
        dz = gz[:, None, None] - tc * vz
        d = np.sqrt(dx * dx + dy * dy + dz * dz)
        rad = r0 + (r1 - r0) * tc
        mask = in_len & (d <= rad)
        sub_m = mat[iz0:iz1, iy0:iy1, ix0:ix1]
        sub_b = bias[iz0:iz1, iy0:iy1, ix0:ix1]
        sub_m[mask] = m
        sub_b[mask] = b
        if hollow_r > 0.0:
            bore = in_len & (t >= 1.0 - bore_frac) & (d <= hollow_r)
            sub_m[bore] = bore_m
            sub_b[bore] = 0.0

    _do(p0, p1)
    if mirror_y:
        _do((p0[0], 2 * CY - p0[1], p0[2]), (p1[0], 2 * CY - p1[1], p1[2]))


def stamp_pipe_path(pts, r, m, collar_m=M_GUN, mirror_y=False):
    for i in range(len(pts) - 1):
        stamp_capsule(pts[i], pts[i + 1], r, r, m, mirror_y=mirror_y)
    if collar_m is not None:
        for p in (pts[0], pts[-1]):
            stamp_ellipsoid(p[0], p[1], p[2], r * 1.4, r * 1.4, r * 1.4, collar_m, mirror_y=mirror_y)


def stamp_fang(x, y, z_base, dz_dir, length, rx, ry, mirror_y=False):
    """Crisp sharp 16-bit steel fang pyramid pointing up (+1) or down (-1)."""
    def _do(cy_):
        for step in range(int(round(length)) + 1):
            u = step / max(length, 1.0)
            r_x = max(0.35, rx * (1.0 - 0.88 * u))
            r_y = max(0.35, ry * (1.0 - 0.88 * u))
            zc = z_base + dz_dir * step
            stamp_ellipsoid(x - 0.25 * u, cy_, zc, r_x, r_y, 0.75, M_STEEL, b=0.22 * (1.0 - u))

    _do(y)
    if mirror_y:
        _do(2 * CY - y)


def interp_stations(stations, x_q):
    if x_q <= stations[0][0]:
        return stations[0][1:]
    if x_q >= stations[-1][0]:
        return stations[-1][1:]
    for i in range(len(stations) - 1):
        x0, x1 = stations[i][0], stations[i + 1][0]
        if x0 <= x_q <= x1:
            t = (x_q - x0) / max(1e-6, (x1 - x0))
            return tuple(stations[i][k] * (1.0 - t) + stations[i + 1][k] * t for k in range(1, len(stations[0])))
    return stations[-1][1:]


# ==============================================================================
# 5. Build the Complete 4-View Orthographic Mecha Sperm Whale Boss!
# ==============================================================================
def build_whale_volume():
    # --- A. Main Chamfered Sperm-Whale Hull (EXACT SIDE / TOP / FRONT / REAR proportions!) ---
    # Each station: (x, half_w, z_bot, z_top, chamfer)
    hull_stations = [
        (11.0,  7.5, 22.5, 34.5, 0.42),  # Blunt chamfered prow face (FRONT VIEW!)
        (14.5, 12.2, 19.5, 38.5, 0.36),  # Forehead bevel flare
        (22.0, 15.0, 18.0, 40.2, 0.32),  # Wide rectangular-chamfered brow (TOP VIEW!)
        (38.0, 15.6, 17.8, 40.6, 0.30),  # Massive head mid
        (51.0, 15.8, 18.2, 41.0, 0.30),  # Head rear crown
        (59.0, 12.8, 13.8, 41.2, 0.32),  # Mechanical belly recess
        (73.0, 15.4, 12.2, 40.6, 0.32),  # Main carapace peak
        (90.0, 14.0, 13.4, 37.8, 0.34),  # Torso arch
        (106.0, 10.6, 16.0, 33.0, 0.36), # Aft taper 1
        (119.0,  7.2, 18.6, 28.4, 0.38), # Aft taper 2 (framed by 4 quad thrusters!)
        (128.0,  4.4, 20.6, 25.4, 0.40), # Tail hinge collar
    ]

    for x in range(11, 129):
        hw, zb, zt, ch = interp_stations(hull_stations, float(x))
        zc = 0.5 * (zb + zt)
        hz = max(0.5, 0.5 * (zt - zb))
        iy0, iy1 = max(0, int(CY - hw - 1)), min(H, int(CY + hw + 2))
        iz0, iz1 = max(0, int(zb - 1)), min(D, int(zt + 2))
        dy = np.abs(np.arange(iy0, iy1, dtype=np.float32) - CY)[None, :] / max(hw, 0.5)
        dz = np.abs(np.arange(iz0, iz1, dtype=np.float32) - zc)[:, None] / hz
        # Chamfered octagon cross-section (matches FRONT VIEW blunt octagon forehead dead-on!)
        inside = (dy <= 1.0) & (dz <= 1.0) & ((dy + dz) <= (2.0 - ch))
        sub_m = mat[iz0:iz1, iy0:iy1, x]
        sub_b = bias[iz0:iz1, iy0:iy1, x]

        # Mechanical belly bay under x=54..72 is dark gunmetal skeleton
        if 54 <= x <= 72:
            belly = inside & (np.arange(iz0, iz1)[:, None] < 21.0)
            armor = inside & (~belly)
            sub_m[armor] = M_PURPLE
            sub_m[belly] = M_GUN
        else:
            sub_m[inside] = M_PURPLE

        # Dark slate underside keel plate
        keel = inside & (np.arange(iz0, iz1)[:, None] <= zb + 1.5)
        sub_m[keel] = M_SLATE

        # Subtle pixel-art armor panel seams & rivets along outer hull skin only
        z_arr = np.arange(iz0, iz1, dtype=np.int32)[:, None]
        y_arr = np.abs(np.arange(iy0, iy1, dtype=np.float32) - CY)[None, :]
        on_side_skin = y_arr >= (hw - 2.0)
        seam_x = (x in (20, 32, 44, 54))
        seam_z = ((z_arr == 28) | (z_arr == 35)) & on_side_skin
        if seam_x:
            sub_b[inside] = -0.22
        else:
            sub_b[inside & seam_z] = -0.16
        # Crisp 1px rivets near plate corners
        riv = inside & on_side_skin & ((x % 12) in (2, 10)) & ((z_arr == 26) | (z_arr == 30) | (z_arr == 37))
        sub_b[riv] = 0.22

    # --- B. 6 Swept-Back Overlapping Carapace Armor Bands (SIDE & TOP VIEW signature!) ---
    carapace_xs = (53, 66, 80, 93, 105, 115)
    for idx, cx in enumerate(carapace_xs):
        bw = 5 if idx < 4 else 4
        band_mat = M_PURPLE if (idx % 2 == 0) else M_SLATE
        for dx_i in range(-bw // 2, bw // 2 + 1):
            for z in range(16, 44):
                x = int(round(cx + dx_i - (z - 28) * 0.24))
                if not (12 <= x <= 126):
                    continue
                hw, zb, zt, ch = interp_stations(hull_stations, float(x))
                if z < zb + (4.0 if idx < 3 else 0.5) or z > zt + 1.4:
                    continue
                zc = 0.5 * (zb + zt)
                hz = max(0.5, 0.5 * (zt - zb)) + 1.1
                hw_b = hw + 1.25
                iy0, iy1 = max(0, int(CY - hw_b - 1)), min(H, int(CY + hw_b + 2))
                dy_abs = np.abs(np.arange(iy0, iy1, dtype=np.float32) - CY)
                dy_n = dy_abs / hw_b
                dz_n = abs(z - zc) / hz
                outer = (dy_n <= 1.0) & (dz_n <= 1.0) & ((dy_n + dz_n) <= (2.0 - ch))
                # Inner hull shell exclusion so it stays an outer armor rib
                dy_in = dy_abs / max(0.5, hw - 0.8)
                dz_in = abs(z - zc) / max(0.5, 0.5 * (zt - zb) - 0.8)
                inner = (dy_in <= 1.0) & (dz_in <= 1.0) & ((dy_in + dz_in) <= (2.0 - ch))
                shell = outer & (~inner)
                mat[z, iy0:iy1, x][shell] = band_mat
                # Ribbed edge bevel highlight on leading edge
                if dx_i == -bw // 2:
                    bias[z, iy0:iy1, x][shell] = 0.22
                elif dx_i == bw // 2:
                    bias[z, iy0:iy1, x][shell] = -0.32

    # --- C. Forehead Top Bridge Red Sensor (SIDE, TOP & FRONT VIEW!) ---
    stamp_box(19, 25, CY - 3.2, CY + 3.2, 40, 42, M_SLATE)
    stamp_box(18, 19, CY - 2.0, CY + 2.0, 40, 42, M_RED_E, b=0.55)

    # --- D. Nose Cheek Crimson Ball-Turrets + Upper Cheek Twin Cannons + Cheek Slits ---
    # Nose cheek crimson ball-turret (L/R)
    stamp_ellipsoid(21.5, CY - 13.8, 25.0, 2.8, 2.5, 2.6, M_CRIMSON, mirror_y=True)
    stamp_capsule((21.0, CY - 14.2, 25.0), (10.0, CY - 14.2, 25.0), 1.05, 0.95, M_GUN, hollow_r=0.55, mirror_y=True)
    # Upper cheek twin cannons (L/R)
    stamp_box(36, 44, CY - 16.5, CY - 14.5, 32, 36, M_CRIMSON, mirror_y=True)
    for cz in (33.0, 35.4):
        stamp_capsule((36.5, CY - 16.0, cz), (24.5, CY - 16.0, cz), 0.90, 0.80, M_GUN, hollow_r=0.45, mirror_y=True)
    # Diagonal gill cooling slits on nose cheek
    for gi in range(3):
        stamp_box(29 + gi * 2, 30 + gi * 2, CY - 15.8, CY - 14.6, 27, 30, M_SLATE, b=-0.4, mirror_y=True)

    # --- E. Fierce Glowing Red Mechanical Eyes + Brow Armor + Front Cheek Sensors ---
    # Angled brow armor plate + crimson trim + dark socket + glowing red orb eye!
    stamp_capsule((41.0, CY - 15.6, 26.8), (52.5, CY - 15.6, 28.6), 1.45, 1.35, M_PURPLE, mirror_y=True)
    stamp_capsule((41.5, CY - 16.0, 25.8), (51.5, CY - 16.0, 27.4), 0.75, 0.75, M_CRIMSON, mirror_y=True)
    stamp_box(43, 51, CY - 16.2, CY - 14.2, 22, 26, M_SLATE, mirror_y=True)
    stamp_ellipsoid(47.0, CY - 16.0, 24.4, 2.8, 1.8, 1.9, M_RED_E, b=0.45, mirror_y=True)
    # Bright white-hot pupil pixel in eye center
    stamp_ellipsoid(46.5, CY - 16.7, 24.5, 1.1, 0.9, 0.9, M_RED_E, b=0.95, mirror_y=True)
    # Forward-facing cheek red sensor (visible in FRONT VIEW!)
    stamp_capsule((29.5, CY - 14.6, 25.2), (27.5, CY - 15.2, 25.2), 1.4, 1.2, M_SLATE, mirror_y=True)
    stamp_ellipsoid(27.4, CY - 15.2, 25.2, 0.95, 0.95, 0.95, M_RED_E, b=0.65, mirror_y=True)

    # --- F. Upper Mouth Cavity + Lower Jaw + Interlocking Steel Fangs + Mouth Plasma Core ---
    # Carve dark mouth gap between upper snout (z=18) and lower jaw (z=14..17) so teeth silhouette pops!
    stamp_box(18, 52, CY - 10.5, CY + 10.5, 16, 19, M_BORE)
    # Deep glowing red plasma cannon core inside mouth
    stamp_box(29, 48, CY - 4.5, CY + 4.5, 16, 18, M_RED_E, b=0.6)

    # Armored Lower Jaw (closed menacing shark/whale grin matching SIDE & FRONT VIEW!)
    jaw_stations = [
        (17.5,  5.6, 12.2, 15.6, 0.38),
        (25.0,  8.6, 10.8, 15.8, 0.34),
        (40.0,  9.8, 10.6, 16.0, 0.34),
        (53.0, 10.4, 11.4, 17.5, 0.36),
        (56.5,  9.6, 13.0, 18.5, 0.40),
    ]
    for x in range(17, 57):
        hw, zb, zt, ch = interp_stations(jaw_stations, float(x))
        zc = 0.5 * (zb + zt)
        hz = max(0.5, 0.5 * (zt - zb))
        iy0, iy1 = max(0, int(CY - hw - 1)), min(H, int(CY + hw + 2))
        iz0, iz1 = max(0, int(zb - 1)), min(D, int(zt + 2))
        dy = np.abs(np.arange(iy0, iy1, dtype=np.float32) - CY)[None, :] / max(hw, 0.5)
        dz = np.abs(np.arange(iz0, iz1, dtype=np.float32) - zc)[:, None] / hz
        inside = (dy <= 1.0) & (dz <= 1.0) & ((dy + dz) <= (2.0 - ch))
        mat[iz0:iz1, iy0:iy1, x][inside] = M_PURPLE
    # Jaw hinge drum + copper pin + hazard stripe + jaw copper hydraulic tube
    stamp_capsule((53.0, CY - 11.8, 17.2), (53.0, CY + 11.8, 17.2), 2.1, 2.1, M_GUN)
    stamp_ellipsoid(53.0, CY - 12.5, 17.2, 1.2, 0.9, 1.2, M_COPPER, mirror_y=True)
    for hx in range(23, 30):
        hm = M_HAZARD if ((hx % 2) == 0) else M_SLATE
        stamp_box(hx, hx, CY - 9.4, CY - 8.4, 12, 13, hm, mirror_y=True)
    stamp_pipe_path([(52.0, CY - 10.5, 15.2), (40.0, CY - 10.8, 13.8), (29.0, CY - 9.6, 13.4)], 0.65, M_COPPER, M_GUN, mirror_y=True)

    # Interlocking forged steel fangs (8 side pairs + 4 front incisors — gleaming white grin in SIDE, FRONT & 3/4!)
    for kt in range(8):
        tx = 19.5 + kt * 3.9
        ty = CY - (7.2 + 3.8 * math.sin((kt + 1) / 9.0 * math.pi * 0.72))
        stamp_fang(tx, ty, 19.2, -1.0, 3.2, 1.20, 1.05, mirror_y=True)
    for kt in range(7):
        tx = 21.4 + kt * 3.9
        ty = CY - (6.8 + 3.5 * math.sin((kt + 1) / 8.0 * math.pi * 0.72))
        stamp_fang(tx, ty, 14.5, +1.0, 3.2, 1.15, 1.05, mirror_y=True)
    # Front incisors (iconic FRONT VIEW menacing smile!)
    for f_dy, fx in ((1.8, 16.8), (4.6, 17.6)):
        stamp_fang(fx, CY - f_dy, 19.2, -1.0, 3.1, 1.10, 1.05, mirror_y=True)
        stamp_fang(fx + 0.5, CY - (f_dy - 0.8), 14.5, +1.0, 3.0, 1.10, 1.05, mirror_y=True)

    # --- G. Exposed Curved Copper & Gunmetal Belly Pipes + Mechanical Grille ---
    stamp_box(55, 66, CY - 15.8, CY - 14.0, 29, 33, M_GUN, mirror_y=True)
    for vx in (57, 60, 63):
        stamp_box(vx, vx, CY - 16.2, CY - 15.4, 29, 33, M_SLATE, mirror_y=True)
    stamp_pipe_path([(52, CY - 12.2, 20.5), (60, CY - 14.4, 17.5), (72, CY - 14.2, 18.2), (84, CY - 13.0, 20.8)], 0.95, M_COPPER, M_GUN, mirror_y=True)
    stamp_pipe_path([(54, CY - 11.8, 17.8), (63, CY - 13.8, 14.8), (76, CY - 13.6, 15.8), (89, CY - 12.2, 18.8)], 0.85, M_GUN, M_SLATE, mirror_y=True)
    stamp_pipe_path([(96, CY - 11.8, 17.2), (105, CY - 10.6, 17.8), (115, CY - 8.4, 19.6)], 0.82, M_COPPER, M_GUN, mirror_y=True)

    # --- H. Twin Outward-Angled Armored Smokestacks (FRONT / REAR / TOP / SIDE VIEW!) ---
    stamp_box(80, 86, CY - 7.5, CY - 3.8, 39, 41, M_SLATE, mirror_y=True)
    stamp_capsule((82.0, CY - 5.6, 40.0), (85.5, CY - 8.8, 49.5), 1.95, 2.15, M_SLATE, hollow_r=1.25, bore_m=M_BORE, bore_frac=0.45, mirror_y=True)
    stamp_capsule((84.2, CY - 7.7, 46.2), (84.8, CY - 8.3, 47.8), 2.35, 2.35, M_COPPER, mirror_y=True)
    stamp_box(83, 84, CY - 9.2, CY - 8.2, 43, 45, M_ORG_E, b=0.4, mirror_y=True)

    # --- I. 3 Dorsal Turrets + Secondary Rear Spine Mini-Turret ---
    # 1) Front Dorsal Turret
    stamp_capsule((43, CY, 39.5), (43, CY, 42.2), 4.8, 4.4, M_SLATE)
    stamp_box(38, 48, CY - 3.6, CY + 3.6, 42, 45, M_CRIMSON)
    stamp_box(42, 47, CY - 2.4, CY + 2.4, 45, 46, M_PURPLE)
    stamp_box(41, 41, CY - 1.5, CY + 1.5, 45, 46, M_RED_E, b=0.5)
    for dy in (-1.6, +1.6):
        stamp_capsule((38.5, CY + dy, 43.8), (34.5, CY + dy, 44.0), 1.1, 1.0, M_SLATE)
        stamp_capsule((34.8, CY + dy, 44.0), (28.5, CY + dy, 44.4), 0.90, 0.85, M_GUN, hollow_r=0.45)

    # 2) Middle Hero Dorsal Turret (tallest silhouette peak!)
    stamp_capsule((68, CY, 40.0), (68, CY, 43.2), 6.8, 6.0, M_SLATE)
    stamp_box(62, 75, CY - 4.4, CY + 4.4, 43, 48, M_CRIMSON)
    stamp_box(65, 74, CY - 3.0, CY + 3.0, 48, 49, M_PURPLE)
    stamp_box(64, 64, CY - 1.8, CY + 1.8, 48, 49, M_RED_E, b=0.5)
    # Tall steel commander antenna
    stamp_capsule((72.5, CY + 2.4, 49.0), (74.2, CY + 2.4, 53.0), 0.55, 0.45, M_STEEL)
    # Twin elevated barrels (+11 deg) with copper collars!
    for dy in (-2.0, +2.0):
        stamp_capsule((62.5, CY + dy, 46.2), (56.5, CY + dy, 47.4), 1.30, 1.20, M_GUN)
        stamp_capsule((56.8, CY + dy, 47.3), (55.6, CY + dy, 47.6), 1.45, 1.45, M_COPPER)
        stamp_capsule((55.8, CY + dy, 47.6), (48.0, CY + dy, 49.2), 1.05, 0.98, M_GUN, hollow_r=0.52)

    # 3) Rear Domed Crimson Turret (aimed AFT-UPWARD matching SIDE / TOP / REAR VIEW!)
    stamp_capsule((97, CY, 34.5), (97, CY, 37.5), 6.0, 5.4, M_SLATE)
    stamp_ellipsoid(97.0, CY, 37.2, 6.0, 5.6, 5.2, M_CRIMSON, z_min=37.0)
    stamp_box(96, 99, CY - 1.8, CY + 1.8, 42, 43, M_SLATE)
    stamp_box(99, 99, CY - 1.2, CY + 1.2, 42, 43, M_RED_E, b=0.5)
    for dy in (-1.8, +1.8):
        stamp_capsule((101.0, CY + dy, 39.8), (105.0, CY + dy, 41.0), 1.1, 1.0, M_SLATE)
        stamp_capsule((104.5, CY + dy, 40.9), (112.5, CY + dy, 43.2), 0.92, 0.85, M_GUN, hollow_r=0.45)

    # 4) Secondary Aft Mini-Turret on Rear Spine
    stamp_ellipsoid(112.0, CY, 31.2, 3.0, 2.8, 2.4, M_CRIMSON, z_min=31.0)
    stamp_capsule((113.5, CY, 32.0), (121.0, CY, 33.8), 0.78, 0.72, M_GUN, hollow_r=0.38)

    # --- J. Outward-Angled Shoulder Crimson Dome Twin Cannons + Mid-Flank Red Plasma Cannons (L/R) ---
    stamp_capsule((75.0, CY - 13.5, 31.5), (75.0, CY - 18.0, 32.0), 3.4, 3.0, M_SLATE, mirror_y=True)
    stamp_ellipsoid(75.0, CY - 18.5, 32.0, 5.0, 4.2, 4.6, M_CRIMSON, mirror_y=True)
    # Twin shoulder barrels pointing forward (-X), outward (-Y/+Y), upward (+Z) matching FRONT & REAR VIEW!
    for dz in (-1.5, +1.6):
        p0 = (73.5, CY - 18.5, 32.0 + dz)
        p_mid = (65.0, CY - 22.2, 34.4 + dz)
        p_end = (56.5, CY - 26.0, 36.8 + dz)
        stamp_capsule(p0, p_mid, 1.25, 1.15, M_CRIMSON, mirror_y=True)
        stamp_capsule((65.6, CY - 21.9, 34.2 + dz), (64.4, CY - 22.5, 34.6 + dz), 1.40, 1.40, M_COPPER, mirror_y=True)
        stamp_capsule(p_mid, p_end, 1.05, 0.98, M_GUN, hollow_r=0.52, mirror_y=True)

    # Lower Mid-Flank Twin Red-Core Plasma Cannon (horizontal forward -X)
    stamp_box(74, 83, CY - 19.2, CY - 15.8, 23, 27, M_SLATE, mirror_y=True)
    stamp_capsule((82.0, CY - 17.5, 25.0), (75.5, CY - 17.5, 25.0), 1.5, 1.5, M_RED_E, b=0.55, mirror_y=True)
    for cx_r in (80.5, 77.0):
        stamp_capsule((cx_r + 0.6, CY - 17.5, 25.0), (cx_r - 0.6, CY - 17.5, 25.0), 1.8, 1.8, M_COPPER, mirror_y=True)
    for dz in (-1.0, +1.0):
        stamp_capsule((75.5, CY - 17.6, 25.0 + dz), (62.0, CY - 17.6, 25.0 + dz), 0.78, 0.72, M_CRIMSON, hollow_r=0.38, mirror_y=True)

    # --- K. Twin Under-Chin 6-Barrel Gatlings + Hanging Golden Brass Ammo Belt Loops (L/R) ---
    # Mount pylon + receiver + tucked aft ammo drum + 6-barrel steel rotary cluster + U-loop brass belt!
    gx0, gy0, gz0 = 47.0, CY - 9.4, 10.0
    stamp_capsule((gx0, gy0, 14.5), (gx0, gy0, 11.2), 1.7, 1.7, M_GUN, mirror_y=True)
    stamp_box(42, 51, gy0 - 2.2, gy0 + 2.2, 8, 12, M_GUN, mirror_y=True)
    stamp_box(43, 49, gy0 - 1.5, gy0 + 1.5, 12, 13, M_PURPLE, mirror_y=True)
    # Tucked aft ammo drum so FRONT VIEW clearly reveals the 6-barrel rotary gun faces!
    stamp_capsule((52.0, gy0 - 2.6, 9.2), (47.5, gy0 - 2.6, 9.2), 2.2, 2.2, M_SLATE, mirror_y=True)
    stamp_capsule((52.4, gy0 - 2.6, 9.2), (51.4, gy0 - 2.6, 9.2), 2.4, 2.4, M_COPPER, mirror_y=True)
    stamp_capsule((48.2, gy0 - 2.6, 9.2), (47.2, gy0 - 2.6, 9.2), 2.4, 2.4, M_COPPER, mirror_y=True)
    # Bold drooping U-loop brass cartridge belt (matching SIDE, FRONT & REAR VIEW!)
    belt_pts = [
        (46.5, gy0 - 1.2, 8.2),
        (47.2, gy0 - 2.2, 4.6),
        (49.8, gy0 - 2.6, 3.2),
        (52.4, gy0 - 2.2, 4.8),
        (53.2, gy0 - 1.5, 9.2),
        (52.6, gy0 - 0.8, 12.2),
    ]
    for i in range(len(belt_pts) - 1):
        pA, pB = belt_pts[i], belt_pts[i + 1]
        for st in range(3):
            u = (st + 0.5) / 3.0
            bx = pA[0] + (pB[0] - pA[0]) * u
            by = pA[1] + (pB[1] - pA[1]) * u
            bz = pA[2] + (pB[2] - pA[2]) * u
            stamp_ellipsoid(bx, by, bz, 0.85, 1.55, 0.80, M_COPPER, b=0.25 if (st % 2 == 0) else -0.15, mirror_y=True)
    # 6 rotary steel barrels (clear ring of 6 muzzles in FRONT VIEW!)
    for k in range(6):
        ang = math.radians(k * 60.0 + 30.0)
        by = gy0 + math.cos(ang) * 1.55
        bz = gz0 + math.sin(ang) * 1.55
        stamp_capsule((42.0, by, bz), (27.5, by, bz), 0.62, 0.62, M_STEEL, hollow_r=0.32, mirror_y=True)
    # 3 dark barrel clamps + gunmetal front collar
    for cx_c in (38.0, 33.2, 29.0):
        stamp_capsule((cx_c + 0.6, gy0, gz0), (cx_c - 0.6, gy0, gz0), 2.35, 2.35, M_SLATE, mirror_y=True)

    # --- L. Armed Swept Pectoral Fins (WIDE TOP SPAN = 86 px & -20° DOWNWARD FRONT ANHEDRAL!) ---
    # Root socket
    stamp_box(66, 75, CY - 15.8, CY - 12.2, 14, 19, M_SLATE, mirror_y=True)
    # Swept airfoil wing stations: (dist_y_from_center, x_lead, x_trail, z_bot, z_top)
    fin_stations = [
        (14.0, 66.0, 79.0, 14.4, 18.6),
        (23.5, 71.5, 84.5, 11.4, 15.2),
        (33.5, 78.5, 90.0,  8.0, 11.0),
        (43.0, 85.0, 93.5,  5.2,  7.4),
    ]
    for dy_i in range(14, 44):
        xl, xt, zb, zt = interp_stations(fin_stations, float(dy_i))
        zc = 0.5 * (zb + zt)
        hz = max(0.5, 0.5 * (zt - zb))
        for x in range(int(xl), int(xt) + 1):
            u_x = (x - xl) / max(1.0, (xt - xl))
            # Airfoil bevel taper at leading/trailing edge
            taper = min(1.0, min(u_x * 4.5, (1.0 - u_x) * 4.5))
            hz_x = max(0.5, hz * taper)
            iz0, iz1 = max(0, int(zc - hz_x)), min(D, int(zc + hz_x) + 1)
            y_l = int(math.floor(CY - dy_i))
            y_r = int(math.ceil(CY + dy_i))
            if 0 <= y_l < H:
                mat[iz0:iz1, y_l, x] = M_PURPLE
                if (dy_i in (22, 32)) or (abs(u_x - 0.5) < 0.06):
                    bias[iz0:iz1, y_l, x] = -0.28
            if 0 <= y_r < H:
                mat[iz0:iz1, y_r, x] = M_PURPLE
                if (dy_i in (22, 32)) or (abs(u_x - 0.5) < 0.06):
                    bias[iz0:iz1, y_r, x] = -0.28

    # Wingtip glowing red strobe (crisp 2px accent matching TOP / FRONT / SIDE VIEW!)
    stamp_box(88, 91, CY - 43.2, CY - 42.2, 5, 6, M_RED_E, b=0.55, mirror_y=True)

    # Over-Wing Crimson Twin Gun Pod
    wy, wz = CY - 23.0, 15.6
    stamp_box(72, 81, wy - 2.2, wy + 2.2, wz - 1.5, wz + 1.4, M_CRIMSON, mirror_y=True)
    for ddy in (-0.95, +0.95):
        stamp_capsule((72.5, wy + ddy, wz + 0.2), (62.0, wy + ddy, wz + 0.2), 0.75, 0.68, M_GUN, hollow_r=0.36, mirror_y=True)

    # Under-Wing Guided Missiles x2 per wing (visible in FRONT, REAR, TOP & SIDE views!)
    for mx, m_dy, mz in ((75.0, 22.5, 9.6), (81.0, 31.5, 6.4)):
        my = CY - m_dy
        stamp_box(mx - 3, mx + 4, my - 0.6, my + 0.6, mz + 1, mz + 3, M_GUN, mirror_y=True)
        stamp_capsule((mx + 5.2, my, mz), (mx - 5.2, my, mz), 1.35, 1.35, M_SLATE, mirror_y=True)
        stamp_capsule((mx - 3.6, my, mz), (mx - 4.8, my, mz), 1.48, 1.48, M_COPPER, mirror_y=True)
        stamp_capsule((mx - 5.2, my, mz), (mx - 9.0, my, mz), 1.35, 0.35, M_CRIMSON, mirror_y=True)
        # Missile cruciform crimson tail fins
        stamp_box(mx + 2, mx + 5, my - 2.4, my + 2.4, mz, mz, M_CRIMSON, mirror_y=True)
        stamp_box(mx + 2, mx + 5, my, my, mz - 2.4, mz + 2.4, M_CRIMSON, mirror_y=True)

    # --- M. Rear 2x2 Quad Torpedo Boosters (100% UNOBSTRUCTED GLOWING ORANGE RINGS IN REAR VIEW!) ---
    stamp_box(116, 123, CY - 7.5, CY + 7.5, 21, 29, M_SLATE)
    thruster_pods = [
        (CY - 6.8, 29.8, -0.06),  # Upper-Left
        (CY + 6.8, 29.8, -0.06),  # Upper-Right
        (CY - 8.2, 22.0, +0.08),  # Lower-Left
        (CY + 8.2, 22.0, +0.08),  # Lower-Right
    ]
    for py, pz, slope in thruster_pods:
        # Pylon strut
        stamp_capsule((119.0, CY + (py - CY) * 0.45, 25.0), (119.0, py, pz), 1.5, 1.5, M_GUN)
        # Torpedo nose cone -> copper collar -> purple casing -> copper collar -> flared fluted nozzle -> blazing orange core!
        p_nose = (107.0, py, pz - slope * 12.0)
        p_c1   = (112.5, py, pz - slope * 6.5)
        p_c2   = (120.5, py, pz + slope * 1.5)
        p_noz  = (122.0, py, pz + slope * 3.0)
        p_end  = (129.5, py, pz + slope * 10.5)
        stamp_capsule(p_nose, p_c1, 0.6, 3.3, M_SLATE)
        stamp_capsule(p_c1, (p_c1[0] + 1.6, py, p_c1[2] + slope * 1.6), 3.6, 3.6, M_COPPER)
        stamp_capsule((p_c1[0] + 1.4, py, p_c1[2] + slope * 1.4), p_c2, 3.4, 3.6, M_PURPLE)
        stamp_capsule(p_c2, p_noz, 3.85, 3.85, M_COPPER)
        # Flared hollow gunmetal bell nozzle with bright concentric orange inner glow!
        stamp_capsule(p_noz, p_end, 3.2, 4.3, M_GUN, hollow_r=3.35, bore_m=M_ORG_E, bore_frac=0.65)
        # Extra white-hot inner plasma core center (makes concentric 16-bit thruster rings POP in REAR VIEW!)
        stamp_capsule((124.5, py, pz + slope * 5.5), (130.5, py, pz + slope * 11.5), 2.1, 1.3, M_ORG_E, b=0.85)

    # --- N. Symmetric Downward-Arched Crescent Whale Flukes (SITS CLEANLY BELOW ALL 4 THRUSTERS!) ---
    tail_stations = [
        (127.0, 4.4, 20.4, 25.2, 0.38),
        (134.0, 3.8, 19.6, 24.0, 0.38),
        (140.0, 3.2, 18.8, 22.8, 0.40),
        (147.0, 2.2, 18.2, 21.4, 0.42),
    ]
    for x in range(127, 148):
        hw, zb, zt, ch = interp_stations(tail_stations, float(x))
        zc = 0.5 * (zb + zt)
        hz = max(0.5, 0.5 * (zt - zb))
        iy0, iy1 = max(0, int(CY - hw - 1)), min(H, int(CY + hw + 2))
        iz0, iz1 = max(0, int(zb - 1)), min(D, int(zt + 2))
        dy = np.abs(np.arange(iy0, iy1, dtype=np.float32) - CY)[None, :] / max(hw, 0.5)
        dz = np.abs(np.arange(iz0, iz1, dtype=np.float32) - zc)[:, None] / hz
        inside = (dy <= 1.0) & (dz <= 1.0) & ((dy + dz) <= (2.0 - ch))
        mat[iz0:iz1, iy0:iy1, x][inside] = M_PURPLE
    # Articulated dark slate vertebra rings & copper tendons
    for vx, r_s, vz in ((130.5, 4.2, 22.4), (135.5, 3.7, 21.6), (140.5, 3.2, 20.8)):
        stamp_capsule((vx - 0.8, CY, vz), (vx + 0.8, CY, vz), r_s, r_s * 0.95, M_SLATE)
    stamp_pipe_path([(127.5, CY - 3.6, 23.4), (135.0, CY - 3.2, 22.6), (141.5, CY - 2.4, 21.6)], 0.55, M_COPPER, M_GUN, mirror_y=True)

    # Symmetric Crescent Flukes arching smoothly downward below lower thrusters (EXACT REAR & TOP VIEW!)
    fluke_stations = [
        ( 2.0, 138.0, 148.0, 18.2, 21.4),
        ( 9.0, 141.5, 150.8, 16.8, 19.8),
        (16.0, 146.2, 154.0, 15.0, 17.6),
        (22.0, 151.5, 156.5, 13.4, 15.2),
    ]
    for dy_i in range(2, 23):
        xl, xt, zb, zt = interp_stations(fluke_stations, float(dy_i))
        zc = 0.5 * (zb + zt)
        hz = max(0.5, 0.5 * (zt - zb))
        for x in range(int(xl), min(W, int(xt) + 1)):
            u_x = (x - xl) / max(1.0, (xt - xl))
            taper = min(1.0, min(u_x * 4.0, (1.0 - u_x) * 4.0))
            hz_x = max(0.5, hz * taper)
            iz0, iz1 = max(0, int(zc - hz_x)), min(D, int(zc + hz_x) + 1)
            for y_pos in (int(math.floor(CY - dy_i)), int(math.ceil(CY + dy_i))):
                if 0 <= y_pos < H:
                    mat[iz0:iz1, y_pos, x] = M_PURPLE
                    if dy_i in (9, 16):
                        bias[iz0:iz1, y_pos, x] = -0.25

    # Central raised dorsal tail ridge fin (SIDE & REAR VIEW center!)
    for x in range(138, 151):
        u = (x - 138) / 12.0
        z_top_f = int(round(21.5 + 4.8 * u))
        z_bot_f = int(round(19.5 + 2.0 * u))
        stamp_box(x, x, CY - 1.0, CY + 1.0, z_bot_f, z_top_f, M_PURPLE)


# ==============================================================================
# 6. True 16-Bit Pixel-Art Shading + Bayer Dithering + 1px Dark-Ink Outlines!
# ==============================================================================
def shade_voxel_layers():
    """Convert 3D material volume into D transparent RGBA pixel-art layers (D, H, W, 4)."""
    occ = (mat != M_EMPTY).astype(np.float32)

    # Smooth 3D surface normal from central finite differences on occupancy
    p = np.pad(occ, 1, mode="constant", constant_values=0.0)
    nx = p[1:-1, 1:-1, :-2] - p[1:-1, 1:-1, 2:]
    ny = p[1:-1, :-2, 1:-1] - p[1:-1, 2:, 1:-1]
    nz = p[:-2, 1:-1, 1:-1] - p[2:, 1:-1, 1:-1]
    # Also blend 2-step wider finite difference for silky-smooth curved whale normals!
    p2 = np.pad(occ, 2, mode="constant", constant_values=0.0)
    nx += 0.55 * (p2[2:-2, 2:-2, :-4] - p2[2:-2, 2:-2, 4:])
    ny += 0.55 * (p2[2:-2, :-4, 2:-2] - p2[2:-2, 4:, 2:-2])
    nz += 0.55 * (p2[:-4, 2:-2, 2:-2] - p2[4:, 2:-2, 2:-2])
    nlen = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx /= nlen; ny /= nlen; nz /= nlen

    # Classic SNES top-left arcade directional key light (-X nose-forward, -Y slight side, +Z overhead!)
    lx, ly, lz = -0.34, -0.26, 0.90
    l_len = math.sqrt(lx * lx + ly * ly + lz * lz)
    lx /= l_len; ly /= l_len; lz /= l_len

    ndotl = nx * lx + ny * ly + nz * lz  # [-1, +1]
    # Gentle height gradient so upper carapace pops bright and underbelly sits rich & grounded
    z_grad = (np.arange(D, dtype=np.float32)[:, None, None] / (D - 1.0) - 0.45) * 0.28

    # Local crevice AO (count 6-neighbors)
    nbr6 = (
        p[1:-1, 1:-1, :-2] + p[1:-1, 1:-1, 2:]
        + p[1:-1, :-2, 1:-1] + p[1:-1, 2:, 1:-1]
        + p[:-2, 1:-1, 1:-1] + p[2:, 1:-1, 1:-1]
    )
    ao = np.clip(1.0 - 0.045 * np.maximum(0.0, nbr6 - 3.0), 0.72, 1.0)

    # Combined scalar brightness [0.0 .. 1.0] + crisp subtle 2x2 Bayer dithering (clean SNES armor surfaces!)
    lum = np.clip((0.55 + 0.40 * ndotl + z_grad + bias) * ao, 0.0, 1.0)
    bayer_3d = BAYER2[(np.arange(H)[:, None] + np.arange(D)[:, None, None]) % 2, np.arange(W)[None, :] % 2]
    # Map lum [0..1] into ramp indices [1..4] (index 0 reserved for deep shadow / dark ink outline!)
    scaled = np.clip(lum * 3.40 + 0.65 + (bayer_3d - 0.375) * 0.22, 0.5, 4.49)
    ramp_idx = np.clip(np.floor(scaled).astype(np.int32), 1, 4)

    # Boost steel fangs & rotary barrels so they gleam crisply against dark shadow
    is_steel = (mat == M_STEEL)
    ramp_idx[is_steel] = np.clip(ramp_idx[is_steel] + 1, 2, 4)

    # Emissive glow override (self-lit bright core with concentric halo!)
    is_em = (mat == M_RED_E) | (mat == M_ORG_E)
    em_idx = np.clip(np.floor(2.3 + bias * 2.1 + (bayer_3d - 0.375) * 0.18).astype(np.int32), 1, 4)
    ramp_idx[is_em] = em_idx[is_em]

    rgba = np.zeros((D, H, W, 4), dtype=np.uint8)
    for m_id, ramp in PALETTE_RAMPS.items():
        mask = (mat == m_id)
        if not np.any(mask):
            continue
        lut = np.stack(ramp, axis=0)  # (5, 4)
        rgba[mask] = lut[ramp_idx[mask]]

    # Clean 1px dark-ink contour ONLY on steep lower/shadow vertical walls (nz < 0.22) so sloped wings/flukes NEVER zebra-stripe!
    p_xy = np.pad(occ > 0.5, ((0, 0), (1, 1), (1, 1)), mode="constant", constant_values=False)
    touch_air_xy = (
        (~p_xy[:, 1:-1, :-2]) | (~p_xy[:, 1:-1, 2:])
        | (~p_xy[:, :-2, 1:-1]) | (~p_xy[:, 2:, 1:-1])
    )
    edge_shadow = (occ > 0.5) & touch_air_xy & (~is_em) & (~is_steel) & (mat != M_BORE) & (nz < 0.22) & (ndotl < 0.15)
    for m_id, ramp in PALETTE_RAMPS.items():
        em_mask = edge_shadow & (mat == m_id)
        if np.any(em_mask):
            rgba[em_mask] = ramp[0]

    return rgba


# ==============================================================================
# 7. True Multi-Layer Sprite Stacking Renderer (Stacks the Actual Transparent PNGs!)
# ==============================================================================
def render_stacked_view(layers_rgba, yaw_deg, layer_step=1.0, canvas_w=200, canvas_h=176, add_outer_outline=True):
    """
    Pseudo-3D Sprite Stacking:
    Rotates EVERY horizontal transparent pixel-art layer by `yaw_deg` (Nearest-Neighbor!)
    and stacks z = 0 .. D-1 bottom-to-top with vertical offset `-z * layer_step`!
    """
    out = np.zeros((canvas_h, canvas_w, 4), dtype=np.uint8)
    rad = math.radians(yaw_deg)
    ca, sa = math.cos(rad), math.sin(rad)

    n_layers = layers_rgba.shape[0]
    cx_dst = (canvas_w - 1) * 0.5
    cy_dst = (canvas_h - 1) * 0.5 + (n_layers * layer_step) * 0.34
    cx_src = (W - 1) * 0.5
    cy_src = (H - 1) * 0.5

    gy, gx = np.mgrid[0:canvas_h, 0:canvas_w].astype(np.float32)
    dx_base = gx - cx_dst

    for z in range(n_layers):
        layer = layers_rgba[z]
        if not np.any(layer[:, :, 3] > 0):
            continue
        dy_z = gy - (cy_dst - z * layer_step)
        # Inverse rotation (nearest-neighbor pixel lookup -> razor-sharp 1px dots, zero blur!)
        sx = np.rint(ca * dx_base + sa * dy_z + cx_src).astype(np.int32)
        sy = np.rint(-sa * dx_base + ca * dy_z + cy_src).astype(np.int32)
        valid = (sx >= 0) & (sx < W) & (sy >= 0) & (sy < H)
        if not np.any(valid):
            continue
        vy, vx = np.nonzero(valid)
        px = layer[sy[vy, vx], sx[vy, vx]]
        opaque = px[:, 3] > 0
        if np.any(opaque):
            out[vy[opaque], vx[opaque]] = px[opaque]

    if add_outer_outline:
        # Clean 1px 16-bit sprite outer dark ink border on transparent background!
        a = out[:, :, 3] > 0
        pa = np.pad(a, 1, mode="constant", constant_values=False)
        dil = pa[1:-1, :-2] | pa[1:-1, 2:] | pa[:-2, 1:-1] | pa[2:, 1:-1]
        border = dil & (~a)
        out[border] = INK_OUTLINE

    return out


def render_ortho_views(layers_rgba):
    """Exact 4-view orthographic pixel-art projections directly from the 56 transparent layers."""
    def _outline(img):
        a = img[:, :, 3] > 0
        pa = np.pad(a, 1, mode="constant", constant_values=False)
        dil = pa[1:-1, :-2] | pa[1:-1, 2:] | pa[:-2, 1:-1] | pa[2:, 1:-1]
        res = img.copy()
        res[dil & (~a)] = INK_OUTLINE
        return res

    n_layers = layers_rgba.shape[0]
    # SIDE VIEW (looking from -Y toward +Y -> nose left, tail right, Z up!)
    side = np.zeros((n_layers + 8, W + 8, 4), dtype=np.uint8)
    for y in range(H - 1, -1, -1):
        sl = layers_rgba[:, y, :, :]  # (n_layers, W, 4)
        sl_flip = sl[::-1, :, :]      # Z up -> row 0 is top
        m = sl_flip[:, :, 3] > 0
        side[4:4 + n_layers, 4:4 + W][m] = sl_flip[m]
    side = _outline(side)

    # TOP VIEW (looking from +Z down -> nose left, wings up/down!)
    top = np.zeros((H + 8, W + 8, 4), dtype=np.uint8)
    for z in range(n_layers):
        sl = layers_rgba[z]
        m = sl[:, :, 3] > 0
        top[4:4 + H, 4:4 + W][m] = sl[m]
    top = _outline(top)

    # FRONT VIEW (looking from -X toward +X -> nose facing camera, Z up!)
    front = np.zeros((n_layers + 8, H + 8, 4), dtype=np.uint8)
    for x in range(W - 1, -1, -1):
        sl = layers_rgba[:, :, x, :]  # (n_layers, H, 4)
        sl_flip = sl[::-1, ::-1, :]   # Z up, +Y left -> mirrored to match model sheet!
        m = sl_flip[:, :, 3] > 0
        front[4:4 + n_layers, 4:4 + H][m] = sl_flip[m]
    front = _outline(front)

    # REAR VIEW (looking from +X toward -X -> tail & 4 glowing orange thrusters facing camera!)
    rear = np.zeros((n_layers + 8, H + 8, 4), dtype=np.uint8)
    for x in range(W):
        sl = layers_rgba[:, :, x, :]  # (n_layers, H, 4)
        sl_flip = sl[::-1, :, :]
        m = sl_flip[:, :, 3] > 0
        rear[4:4 + n_layers, 4:4 + H][m] = sl_flip[m]
    rear = _outline(rear)

    return side, top, front, rear


def upscale_nearest(img, k):
    return np.repeat(np.repeat(img, k, axis=0), k, axis=1)


def composite_on_bg(fg_rgba, bg_rgb=(22, 26, 36)):
    bg = np.empty_like(fg_rgba)
    bg[:, :, 0] = bg_rgb[0]
    bg[:, :, 1] = bg_rgb[1]
    bg[:, :, 2] = bg_rgb[2]
    bg[:, :, 3] = 255
    m = fg_rgba[:, :, 3] > 0
    bg[m] = fg_rgba[m]
    return bg


def blit_centered(canvas, img, x0, y0, box_w, box_h):
    ih, iw = img.shape[:2]
    ox = x0 + (box_w - iw) // 2
    oy = y0 + (box_h - ih) // 2
    # Clip safely
    sx0, sy0 = max(0, -ox), max(0, -oy)
    dx0, dy0 = max(0, ox), max(0, oy)
    cw = min(iw - sx0, canvas.shape[1] - dx0)
    ch = min(ih - sy0, canvas.shape[0] - dy0)
    if cw <= 0 or ch <= 0:
        return
    sub = img[sy0:sy0 + ch, sx0:sx0 + cw]
    dst = canvas[dy0:dy0 + ch, dx0:dx0 + cw]
    m = sub[:, :, 3] > 0
    dst[m] = sub[m]


# ==============================================================================
# 8. Main Export Pipeline
# ==============================================================================
def main():
    print("1/4 Sculpting 160x96x56 16-bit pixel-art voxel volume...")
    build_whale_volume()
    occupied = int(np.count_nonzero(mat))
    print(f"    Occupied voxels: {occupied:,}")

    print("2/4 Shading with 16-bit hue-shifted palette, 2x2 Bayer dithering & 1px outlines...")
    layers_rgba = shade_voxel_layers()

    # Trim any completely empty bottom/top slices so EVERY saved layer_XX.png has real pixels!
    active_zs = [z for z in range(D) if np.any(layers_rgba[z, :, :, 3] > 0)]
    z_lo, z_hi = active_zs[0], active_zs[-1]
    layers_rgba = layers_rgba[z_lo:z_hi + 1]
    num_layers = layers_rgba.shape[0]

    # Clean old layer PNGs and export all active transparent RGBA PNGs (layer_00.png .. layer_{N-1}.png)
    for old_f in os.listdir(LAYERS_DIR):
        if old_f.startswith("layer_") and old_f.endswith(".png"):
            os.remove(os.path.join(LAYERS_DIR, old_f))
    for z in range(num_layers):
        p = os.path.join(LAYERS_DIR, f"layer_{z:02d}.png")
        write_png_rgba(p, layers_rgba[z])

    # Export combined horizontal Sprite-Stack Strip PNG (W*num_layers x H, transparent RGBA!)
    strip = np.zeros((H, W * num_layers, 4), dtype=np.uint8)
    for z in range(num_layers):
        strip[:, z * W:(z + 1) * W, :] = layers_rgba[z]
    strip_path = os.path.join(OUT_DIR, "mecha_whale_stack_strip.png")
    write_png_rgba(strip_path, strip)

    # Export pixelfx / SpriteStack JSON metadata
    meta = {
        "name": "MechaSpermWhaleBoss",
        "style": "16-bit SNES Arcade Sprite-Stack Pseudo-3D",
        "generator": "tools/generate_mecha_whale_stack.py",
        "frame_size": {"w": W, "h": H},
        "layer_count": num_layers,
        "occupied_voxels": occupied,
        "pivot": {"x": W * 0.5, "y": H * 0.5},
        "recommended_layer_step_px": 1.0,
        "strip_file": "mecha_whale_stack_strip.png",
        "layers_dir": "layers",
        "layer_pattern": "layer_%02d.png",
        "transparent": True,
        "filter": "nearest",
    }
    meta_path = os.path.join(OUT_DIR, "mecha_whale_stack.json")
    with open(meta_path, "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=2, ensure_ascii=False)

    print(f"3/4 Rendering 4-view orthographic pixel-art sheet & {num_layers}-layer contact grid...")
    side, top, front, rear = render_ortho_views(layers_rgba)
    # 2x2 Orthographic sheet upscaled 3x nearest-neighbor for crisp inspection
    ortho_canvas = np.zeros((620, 960, 4), dtype=np.uint8)
    ortho_canvas[:, :, :3] = (20, 24, 34)
    ortho_canvas[:, :, 3] = 255
    blit_centered(ortho_canvas, upscale_nearest(side, 3),   0,   0, 560, 280)
    blit_centered(ortho_canvas, upscale_nearest(front, 3), 560,  0, 400, 280)
    blit_centered(ortho_canvas, upscale_nearest(top, 3),    0, 280, 560, 340)
    blit_centered(ortho_canvas, upscale_nearest(rear, 3), 560, 280, 400, 340)
    write_png_rgba(os.path.join(OUT_DIR, "preview_4view_ortho.png"), ortho_canvas)

    # Save transparent 1x Side / Top / Front / Rear sprites as well!
    write_png_rgba(os.path.join(OUT_DIR, "sprite_ortho_side.png"), side)
    write_png_rgba(os.path.join(OUT_DIR, "sprite_ortho_top.png"), top)
    write_png_rgba(os.path.join(OUT_DIR, "sprite_ortho_front.png"), front)
    write_png_rgba(os.path.join(OUT_DIR, "sprite_ortho_rear.png"), rear)

    # Layer contact grid (8 cols x rows, 160x96 each!)
    rows = (num_layers + 7) // 8
    grid = np.zeros((rows * H, 8 * W, 4), dtype=np.uint8)
    gy, gx = np.mgrid[0:rows * H, 0:8 * W]
    chk = (((gx // 8) + (gy // 8)) % 2 == 0)
    grid[chk] = (28, 32, 44, 255)
    grid[~chk] = (22, 26, 36, 255)
    for z in range(num_layers):
        r, c = divmod(z, 8)
        sub = layers_rgba[z]
        m = sub[:, :, 3] > 0
        grid[r * H:(r + 1) * H, c * W:(c + 1) * W][m] = sub[m]
    write_png_rgba(os.path.join(OUT_DIR, "preview_layers_grid.png"), grid)

    print(f"4/4 Rendering TRUE Stacked-Layer Pseudo-3D Turntable (stacking all {num_layers} transparent PNGs!)...")
    hero_stacked = render_stacked_view(layers_rgba, yaw_deg=-32.0, layer_step=1.0, canvas_w=208, canvas_h=172)
    write_png_rgba(os.path.join(OUT_DIR, "mecha_whale_stacked_hero_1x.png"), hero_stacked)
    write_png_rgba(os.path.join(OUT_DIR, "mecha_whale_stacked_hero_3x.png"), upscale_nearest(hero_stacked, 3))

    # 8-angle 360-degree stacked pseudo-3D turntable showcase sheet (2x4 grid, 2x nearest-neighbor upscale!)
    angles = [
        (  0.0, 1.0),
        (-35.0, 1.0),
        (-90.0, 1.0),
        (-145.0, 1.0),
        (180.0, 1.0),
        (140.0, 1.0),
        ( 90.0, 1.0),
        ( 35.0, 1.0),
    ]
    cw, ch = 196, 176
    tt = np.zeros((2 * ch * 2, 4 * cw * 2, 4), dtype=np.uint8)
    tt[:, :, :3] = (18, 22, 32)
    tt[:, :, 3] = 255
    for idx, (ang, lstep) in enumerate(angles):
        r, c = divmod(idx, 4)
        frame = render_stacked_view(layers_rgba, yaw_deg=ang, layer_step=lstep, canvas_w=cw, canvas_h=ch)
        frame_2x = upscale_nearest(frame, 2)
        blit_centered(tt, frame_2x, c * cw * 2, r * ch * 2, cw * 2, ch * 2)
    write_png_rgba(os.path.join(OUT_DIR, "preview_stacked_360_turntable.png"), tt)

    stg_vert = render_stacked_view(layers_rgba, yaw_deg=-90.0, layer_step=0.75, canvas_w=136, canvas_h=196)
    write_png_rgba(os.path.join(OUT_DIR, "mecha_whale_stacked_vertical_stg_1x.png"), stg_vert)

    print("DONE! Outputs saved to:", OUT_DIR)
    print(f"  - {num_layers} transparent layers: {LAYERS_DIR}\\layer_00.png .. layer_{num_layers-1:02d}.png")
    print(f"  - Strip PNG: {strip_path} ({W * num_layers}x{H} RGBA)")
    print(f"  - Metadata:  {meta_path}")


if __name__ == "__main__":
    main()
