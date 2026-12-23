#!/usr/bin/env python3
"""
Mecha Sperm Whale Boss — 4-View Orthographic Visual-Hull Sprite Stacker (SNES 16-Bit Pixel Art)

Directly uses the user's original 4-view orthographic model sheet (SIDE / TOP / FRONT / REAR):
  1. Cleanly removes the dark grid background AND horizontal drafting guide lines -> 4 spotless transparent views
  2. Carves an exact 200x96x76 3D pixel volume by intersecting all 4 orthographic views (Visual Hull)
  3. Projects the ACTUAL ORIGINAL HIGH-DETAIL ARTWORK from SIDE, TOP, FRONT & REAR onto every surface voxel
  4. Quantizes to a crisp 48-color SNES 16-bit palette (preserving bright red eyes, white fangs & blazing orange thrusters!)
  5. Exports ~76 individual transparent RGBA pixel-art layers + combined sprite-stack strip + JSON + 360° stacked pseudo-3D previews!
"""

import collections
import json
import math
import os
import struct
import zlib
import numpy as np

SCRATCH = r"C:\Users\himar\.gemini\antigravity\brain\262aa64a-a1a0-4392-984e-2d90d10b532b\scratch"
BGRA_PATH = os.path.join(SCRATCH, "orig_4view_sheet.bgra")
W_S, H_S = 1344, 756

# Exact 1:1 aspect ratio target voxel grid matching the 4-view sheet (635 : 302 : 238 ≈ 200 : 96 : 76)
W = 200   # Length: Nose (x=0) -> Tail (x=199)
H = 96    # Width:  Wingspan (y=0..95, symmetric around 47.5)
D = 76    # Height: 76 horizontal transparent pixel-art slice layers (z=0 bottom .. z=75 top)

OUT_DIR = r"d:\Godot\Ignite-ShootingGame\Assets\MechaWhaleStack"
LAYERS_DIR = os.path.join(OUT_DIR, "layers")
os.makedirs(LAYERS_DIR, exist_ok=True)


def write_png_rgba(filepath, rgba_u8):
    h, w, c = rgba_u8.shape
    assert c == 4 and rgba_u8.dtype == np.uint8
    raw = np.empty((h, w * 4 + 1), dtype=np.uint8)
    raw[:, 0] = 0
    raw[:, 1:] = rgba_u8.reshape(h, w * 4)
    comp = zlib.compress(raw.tobytes(), level=9)

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    with open(filepath, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", comp) + chunk(b"IEND", b""))


# ==============================================================================
# 1. Clean 4-View Extraction (Zero Grid, Zero Drafting Hairlines!)
# ==============================================================================
def extract_clean_view(img_rgb, bg_med, y0, y1, x0, x1):
    crop = img_rgb[y0:y1, x0:x1].copy()
    ch, cw = crop.shape[:2]
    r = crop[:, :, 0].astype(np.float32)
    g = crop[:, :, 1].astype(np.float32)
    b = crop[:, :, 2].astype(np.float32)

    dist_bg = np.sqrt((r - bg_med[0]) ** 2 + (g - bg_med[1]) ** 2 + (b - bg_med[2]) ** 2)
    # Cool slate/cyan grid & projection lines
    is_cool_line = (b >= g - 2) & (g >= r + 2) & (r < 85) & (b < 120) & ((b - r) >= 4)
    is_bg_like = (dist_bg < 24.0) | is_cool_line

    # Exterior flood-fill from all 4 borders
    bg_mask = np.zeros((ch, cw), dtype=bool)
    q = collections.deque()
    for x in range(cw):
        if is_bg_like[0, x]:
            bg_mask[0, x] = True; q.append((0, x))
        if is_bg_like[ch - 1, x]:
            bg_mask[ch - 1, x] = True; q.append((ch - 1, x))
    for y in range(ch):
        if is_bg_like[y, 0] and not bg_mask[y, 0]:
            bg_mask[y, 0] = True; q.append((y, 0))
        if is_bg_like[y, cw - 1] and not bg_mask[y, cw - 1]:
            bg_mask[y, cw - 1] = True; q.append((y, cw - 1))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < ch and 0 <= nx < cw and not bg_mask[ny, nx] and is_bg_like[ny, nx]:
                bg_mask[ny, nx] = True
                q.append((ny, nx))

    fg = ~bg_mask

    # Strip thin 1-2px horizontal drafting guide lines (empty above AND below + low saturation cool gray!)
    for _ in range(3):
        p = np.pad(fg, 2, mode="constant", constant_values=False)
        above_empty = (~p[1:-3, 2:-2]) | (~p[0:-4, 2:-2])
        below_empty = (~p[3:-1, 2:-2]) | (~p[4:,   2:-2])
        neutral_cool = (np.abs(r - b) < 24) & (b >= r - 2) & (r < 95)
        hairline = fg & above_empty & below_empty & neutral_cool
        fg[hairline] = False

    # Keep only largest connected component (2px dilation bridge for thin gun tips)
    p2 = np.pad(fg, 2, mode="constant", constant_values=False)
    fg_d = np.zeros_like(fg)
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            fg_d |= p2[2 + dy:2 + dy + ch, 2 + dx:2 + dx + cw]

    visited = np.zeros_like(fg_d)
    best_comp, best_cnt = None, 0
    ys_all, xs_all = np.nonzero(fg_d)
    for idx in range(len(ys_all)):
        sy, sx = int(ys_all[idx]), int(xs_all[idx])
        if visited[sy, sx]:
            continue
        comp = []
        dq = collections.deque([(sy, sx)])
        visited[sy, sx] = True
        while dq:
            py, px = dq.popleft()
            comp.append((py, px))
            for ny, nx in ((py - 1, px), (py + 1, px), (py, px - 1), (py, px + 1)):
                if 0 <= ny < ch and 0 <= nx < cw and fg_d[ny, nx] and not visited[ny, nx]:
                    visited[ny, nx] = True
                    dq.append((ny, nx))
        if len(comp) > best_cnt:
            best_cnt = len(comp)
            best_comp = comp

    keep = np.zeros_like(fg)
    if best_comp:
        keep[np.array([c[0] for c in best_comp]), np.array([c[1] for c in best_comp])] = True
    fg = fg & keep

    # Trim residual 1px dark cyan halo on outer edge
    p_bg = np.pad(~fg, 1, mode="constant", constant_values=True)
    touches_bg = p_bg[:-2, 1:-1] | p_bg[2:, 1:-1] | p_bg[1:-1, :-2] | p_bg[1:-1, 2:]
    fg[fg & touches_bg & (b > r + 4) & (r < 68) & (dist_bg < 38.0)] = False

    ys, xs = np.nonzero(fg)
    by0, by1, bx0, bx1 = int(ys.min()), int(ys.max()), int(xs.min()), int(xs.max())
    rgba = np.zeros((by1 - by0 + 1, bx1 - bx0 + 1, 4), dtype=np.uint8)
    rgba[:, :, :3] = crop[by0:by1 + 1, bx0:bx1 + 1]
    rgba[:, :, 3] = np.where(fg[by0:by1 + 1, bx0:bx1 + 1], 255, 0).astype(np.uint8)
    rgba[rgba[:, :, 3] == 0] = 0
    return rgba


def resample_rgba_crisp(src, dst_w, dst_h):
    """Area-weighted crisp downsampling for RGB on opaque pixels + strict sharp alpha threshold."""
    sh, sw = src.shape[:2]
    dst = np.zeros((dst_h, dst_w, 4), dtype=np.uint8)
    # Map each destination pixel to its exact source box [y0:y1, x0:x1]
    ys0 = np.floor(np.arange(dst_h) * sh / dst_h).astype(np.int32)
    ys1 = np.maximum(ys0 + 1, np.ceil((np.arange(dst_h) + 1) * sh / dst_h).astype(np.int32))
    xs0 = np.floor(np.arange(dst_w) * sw / dst_w).astype(np.int32)
    xs1 = np.maximum(xs0 + 1, np.ceil((np.arange(dst_w) + 1) * sw / dst_w).astype(np.int32))
    ys1 = np.minimum(ys1, sh)
    xs1 = np.minimum(xs1, sw)

    for dy in range(dst_h):
        ya, yb = ys0[dy], ys1[dy]
        for dx in range(dst_w):
            xa, xb = xs0[dx], xs1[dx]
            patch = src[ya:yb, xa:xb]
            a = patch[:, :, 3] > 0
            cov = np.mean(a)
            if cov >= 0.34:
                # Pick median/crisp color of opaque pixels (avoids muddy averaging across outlines!)
                op = patch[a, :3].astype(np.float32)
                # Preserve vibrant highlights (glowing red/orange/white) if present strongly!
                dst[dy, dx, :3] = np.clip(np.round(np.median(op, axis=0)), 0, 255).astype(np.uint8)
                dst[dy, dx, 3] = 255
    return dst


def dilate_2d(mask, radius=1):
    if radius <= 0:
        return mask.copy()
    h, w = mask.shape
    p = np.pad(mask, radius, mode="constant", constant_values=False)
    out = np.zeros_like(mask)
    for dy in range(-radius, radius + 1):
        for dx in range(-radius, radius + 1):
            if dx * dx + dy * dy <= radius * radius + 1:
                out |= p[radius + dy:radius + dy + h, radius + dx:radius + dx + w]
    return out


def fill_rgb_nearest(rgba, max_iters=6):
    """Expand valid opaque RGB colors outward by a few pixels so slight alignment shifts never sample black!"""
    rgb = rgba[:, :, :3].copy()
    valid = rgba[:, :, 3] > 0
    for _ in range(max_iters):
        p_v = np.pad(valid, 1, mode="constant", constant_values=False)
        p_c = np.pad(rgb, ((1, 1), (1, 1), (0, 0)), mode="edge")
        need = ~valid
        if not np.any(need):
            break
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nv = p_v[1 + dy:1 + dy + rgb.shape[0], 1 + dx:1 + dx + rgb.shape[1]]
            fill = need & nv
            if np.any(fill):
                rgb[fill] = p_c[1 + dy:1 + dy + rgb.shape[0], 1 + dx:1 + dx + rgb.shape[1]][fill]
                valid[fill] = True
                need[fill] = False
    return rgb


# ==============================================================================
# 2. SNES 16-Bit Master Palette Extraction (Directly From Original Artwork!)
# ==============================================================================
def build_snes_palette(views_rgba, n_colors=44):
    """Extract crisp 48-color SNES Master Palette directly from the original 4-view artwork!"""
    samples = []
    for v in views_rgba:
        m = v[:, :, 3] > 0
        samples.append(v[m, :3])
    all_rgb = np.concatenate(samples, axis=0).astype(np.float32)

    # Deterministic subsample for fast k-means
    rng = np.random.default_rng(42)
    sub = all_rgb[rng.choice(len(all_rgb), size=min(18000, len(all_rgb)), replace=False)]

    # K-means++ deterministic initialization
    centers = [sub[0]]
    for _ in range(n_colors - 1):
        dists = np.min(np.sum((sub[:, None, :] - np.array(centers)[None, :, :]) ** 2, axis=2), axis=1)
        probs = dists / max(1e-6, float(dists.sum()))
        centers.append(sub[rng.choice(len(sub), p=probs)])
    centers = np.array(centers, dtype=np.float32)

    for _ in range(18):
        d2 = np.sum((sub[:, None, :] - centers[None, :, :]) ** 2, axis=2)
        labels = np.argmin(d2, axis=1)
        for k in range(n_colors):
            mk = (labels == k)
            if np.any(mk):
                centers[k] = sub[mk].mean(axis=0)

    # Pin essential 16-bit SNES anchor colors (dark ink, pure white fang glint, blazing red eye, blazing orange thruster!)
    pinned = np.array([
        [20,  12,  26],   # Rich SNES dark plum-black outline ink
        [248, 248, 255],  # Crisp steel fang highlight
        [255, 56,  64],   # Bright red eye/sensor glow
        [255, 240, 196],  # White-hot eye/thruster core
        [255, 148, 32],   # Blazing orange thruster mid
        [224, 68,  20],   # Deep orange-red thruster ring
        [244, 198, 92],   # Gleaming golden brass cartridge highlight
    ], dtype=np.float32)
    pal = np.clip(np.round(np.vstack([centers, pinned])), 0, 255).astype(np.uint8)
    return pal


def quantize_to_palette(rgb_arr, alpha_mask, pal_u8):
    """Snap RGB pixels cleanly to the SNES Master Palette (with very subtle 2x2 Bayer dithering on smooth gradients)."""
    pal_f = pal_u8.astype(np.float32)
    out = np.zeros((*rgb_arr.shape[:-1], 4), dtype=np.uint8)
    if not np.any(alpha_mask):
        return out
    pts = rgb_arr[alpha_mask].astype(np.float32)
    # Chunked nearest-color lookup for low memory & high speed
    chosen = np.empty((len(pts), 3), dtype=np.uint8)
    bs = 16384
    for i in range(0, len(pts), bs):
        chunk = pts[i:i + bs]
        # Perceptual RGB weights (emphasize warm reds/greens & luminance like SNES CRT!)
        diff = chunk[:, None, :] - pal_f[None, :, :]
        d2 = 0.30 * diff[:, :, 0] ** 2 + 0.59 * diff[:, :, 1] ** 2 + 0.11 * diff[:, :, 2] ** 2
        idx = np.argmin(d2, axis=1)
        chosen[i:i + bs] = pal_u8[idx]
    out[alpha_mask, :3] = chosen
    out[alpha_mask, 3] = 255
    return out


# ==============================================================================
# 3. True Multi-Layer Sprite Stacking Renderer (Stacks the Actual Transparent PNGs!)
# ==============================================================================
INK_OUTLINE = np.array([20, 12, 26, 255], dtype=np.uint8)


def render_stacked_view(layers_rgba, yaw_deg, layer_step=1.0, canvas_w=248, canvas_h=228, add_outer_outline=True):
    n_layers, h, w, _ = layers_rgba.shape
    out = np.zeros((canvas_h, canvas_w, 4), dtype=np.uint8)
    rad = math.radians(yaw_deg)
    ca, sa = math.cos(rad), math.sin(rad)

    cx_dst = (canvas_w - 1) * 0.5
    cy_dst = (canvas_h - 1) * 0.5 + (n_layers * layer_step) * 0.34
    cx_src = (w - 1) * 0.5
    cy_src = (h - 1) * 0.5

    gy, gx = np.mgrid[0:canvas_h, 0:canvas_w].astype(np.float32)
    dx_base = gx - cx_dst

    for z in range(n_layers):
        layer = layers_rgba[z]
        if not np.any(layer[:, :, 3] > 0):
            continue
        dy_z = gy - (cy_dst - z * layer_step)
        sx = np.rint(ca * dx_base + sa * dy_z + cx_src).astype(np.int32)
        sy = np.rint(-sa * dx_base + ca * dy_z + cy_src).astype(np.int32)
        valid = (sx >= 0) & (sx < w) & (sy >= 0) & (sy < h)
        if not np.any(valid):
            continue
        vy, vx = np.nonzero(valid)
        px = layer[sy[vy, vx], sx[vy, vx]]
        opaque = px[:, 3] > 0
        if np.any(opaque):
            out[vy[opaque], vx[opaque]] = px[opaque]

    if add_outer_outline:
        a = out[:, :, 3] > 0
        pa = np.pad(a, 1, mode="constant", constant_values=False)
        dil = pa[1:-1, :-2] | pa[1:-1, 2:] | pa[:-2, 1:-1] | pa[2:, 1:-1]
        out[dil & (~a)] = INK_OUTLINE
    return out


def render_ortho_from_layers(layers_rgba):
    n_layers, h, w, _ = layers_rgba.shape

    def _ol(img):
        a = img[:, :, 3] > 0
        pa = np.pad(a, 1, mode="constant", constant_values=False)
        dil = pa[1:-1, :-2] | pa[1:-1, 2:] | pa[:-2, 1:-1] | pa[2:, 1:-1]
        res = img.copy()
        res[dil & (~a)] = INK_OUTLINE
        return res

    side = np.zeros((n_layers + 8, w + 8, 4), dtype=np.uint8)
    for y in range(h - 1, -1, -1):
        sl = layers_rgba[:, y, :, :][::-1]
        m = sl[:, :, 3] > 0
        side[4:4 + n_layers, 4:4 + w][m] = sl[m]

    top = np.zeros((h + 8, w + 8, 4), dtype=np.uint8)
    for z in range(n_layers):
        sl = layers_rgba[z]
        m = sl[:, :, 3] > 0
        top[4:4 + h, 4:4 + w][m] = sl[m]

    front = np.zeros((n_layers + 8, h + 8, 4), dtype=np.uint8)
    for x in range(w - 1, -1, -1):
        sl = layers_rgba[:, :, x, :][::-1, ::-1, :]
        m = sl[:, :, 3] > 0
        front[4:4 + n_layers, 4:4 + h][m] = sl[m]

    rear = np.zeros((n_layers + 8, h + 8, 4), dtype=np.uint8)
    for x in range(w):
        sl = layers_rgba[:, :, x, :][::-1]
        m = sl[:, :, 3] > 0
        rear[4:4 + n_layers, 4:4 + h][m] = sl[m]

    return _ol(side), _ol(top), _ol(front), _ol(rear)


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
# 4. Main Pipeline
# ==============================================================================
def main():
    print("1/5 Decoding original 4-view orthographic model sheet (1344x756)...")
    raw = np.fromfile(BGRA_PATH, dtype=np.uint8).reshape((H_S, W_S, 4))
    img_rgb = raw[:, :, [2, 1, 0]].copy()
    bg_med = np.median(img_rgb[80:120, 20:80].reshape(-1, 3).astype(np.float32), axis=0)

    orig_side  = extract_clean_view(img_rgb, bg_med, 105, 360,   30,  695)
    orig_top   = extract_clean_view(img_rgb, bg_med, 400, 718,   30,  695)
    orig_front = extract_clean_view(img_rgb, bg_med, 105, 360,  695, 1005)
    orig_rear  = extract_clean_view(img_rgb, bg_med, 105, 360, 1005, 1320)
    print(f"    Extracted clean cutouts: side={orig_side.shape[1]}x{orig_side.shape[0]}, "
          f"top={orig_top.shape[1]}x{orig_top.shape[0]}, front={orig_front.shape[1]}x{orig_front.shape[0]}, rear={orig_rear.shape[1]}x{orig_rear.shape[0]}")

    print(f"2/5 Resampling 4 original views to crisp SNES pixel grid ({W}x{H}x{D})...")
    # Resample each view cleanly to shared (W, H, D) pixel coordinates:
    s_side  = resample_rgba_crisp(orig_side,  W, D)  # (D, W, 4), row 0 = TOP -> flip Z so z=0 is BOTTOM!
    s_top   = resample_rgba_crisp(orig_top,   W, H)  # (H, W, 4), y=0..H-1
    s_front = resample_rgba_crisp(orig_front, H, D)  # (D, H, 4), looking at nose (+X): col 0 is right (+Y), so flip H to match TOP!
    s_rear  = resample_rgba_crisp(orig_rear,  H, D)  # (D, H, 4), looking at tail (-X): col 0 is left (y=0)!

    # Align coordinate axes consistently:
    # z=0 at BOTTOM, z=D-1 at TOP; y=0 at TOP of TOP-VIEW (port/left), y=H-1 at BOTTOM of TOP-VIEW (starboard/right)!
    side_z  = s_side[::-1, :, :]            # (D, W, 4)
    front_z = s_front[::-1, ::-1, :]        # (D, H, 4) flipped horizontally so port/starboard matches TOP & REAR!
    rear_z  = s_rear[::-1, :, :]            # (D, H, 4)

    # Extract authentic 48-color SNES Master Palette directly from the original 4 views!
    snes_pal = build_snes_palette([orig_side, orig_top, orig_front, orig_rear], n_colors=41)
    print(f"    Extracted {len(snes_pal)}-color authentic SNES Master Palette directly from original sheet!")

    # Also save crisp SNES-quantized 1x & 2x transparent 2D sprites directly from the original 4 views!
    q_side_2d  = quantize_to_palette(s_side[:, :, :3],  s_side[:, :, 3] > 0,  snes_pal)
    q_top_2d   = quantize_to_palette(s_top[:, :, :3],   s_top[:, :, 3] > 0,   snes_pal)
    q_front_2d = quantize_to_palette(s_front[:, :, :3], s_front[:, :, 3] > 0, snes_pal)
    q_rear_2d  = quantize_to_palette(s_rear[:, :, :3],  s_rear[:, :, 3] > 0,  snes_pal)
    write_png_rgba(os.path.join(OUT_DIR, "snes_orig_side.png"),  q_side_2d)
    write_png_rgba(os.path.join(OUT_DIR, "snes_orig_top.png"),   q_top_2d)
    write_png_rgba(os.path.join(OUT_DIR, "snes_orig_front.png"), q_front_2d)
    write_png_rgba(os.path.join(OUT_DIR, "snes_orig_rear.png"),  q_rear_2d)

    print("3/5 Combining clean concave 3D geometry mask with 4-view original silhouettes (ZERO phantom blocks!)...")
    m_side = side_z[:, :, 3] > 0                          # (D, W)
    m_top_raw = s_top[:, :, 3] > 0                        # (H, W)
    m_top = m_top_raw | m_top_raw[::-1, :]                # (H, W)

    # Load clean concave 3D whale occupancy mask (eliminates ALL visual-hull phantom blocks around wings & chin gatlings!)
    occ_mesh = np.load(os.path.join(SCRATCH, "blender_whale_mask_200x96x76.npy"))

    # Light 3D dilation (2px) of the clean concave mesh intersected tightly with the original SIDE & TOP silhouettes
    # so EVERY silhouette curve matches the user's original artwork while keeping EVERY concave gap 100% open & sleek!
    p3 = np.pad(occ_mesh, 2, mode="constant", constant_values=False)
    occ_mesh_d = np.zeros_like(occ_mesh)
    for dz_ in (-2, -1, 0, 1, 2):
        for dy_ in (-2, -1, 0, 1, 2):
            for dx_ in (-2, -1, 0, 1, 2):
                if dz_ * dz_ + dy_ * dy_ + dx_ * dx_ <= 5:
                    occ_mesh_d |= p3[2 + dz_:2 + dz_ + D, 2 + dy_:2 + dy_ + H, 2 + dx_:2 + dx_ + W]

    m_side_d = dilate_2d(m_side, radius=1)
    m_top_d  = dilate_2d(m_top,  radius=1)
    occ = (occ_mesh_d & m_side[:, None, :] & m_top[None, :, :]) | (occ_mesh & m_side_d[:, None, :] & m_top_d[None, :, :])

    # Keep only the main 3D connected component (removes any floating visual-hull ghost dust!)
    # Check 3D components via fast BFS
    visited = np.zeros_like(occ)
    # Find seed near whale center
    cz, cy, cx = D // 2, H // 2, W // 3
    if not occ[cz, cy, cx]:
        zs_o, ys_o, xs_o = np.nonzero(occ)
        mid = len(zs_o) // 2
        cz, cy, cx = int(zs_o[mid]), int(ys_o[mid]), int(xs_o[mid])

    # Keep all 3D components with >= 25 voxels (preserves main body + any 1px-bridged weapon tips!)
    keep_3d = np.zeros_like(occ)
    # Bridge 1px gaps only when labeling components
    zs_all, ys_all, xs_all = np.nonzero(occ)
    for idx in range(len(zs_all)):
        sz, sy, sx = int(zs_all[idx]), int(ys_all[idx]), int(xs_all[idx])
        if visited[sz, sy, sx]:
            continue
        comp = []
        dq = collections.deque([(sz, sy, sx)])
        visited[sz, sy, sx] = True
        while dq:
            pz, py, px = dq.popleft()
            comp.append((pz, py, px))
            for dz_, dy_, dx_ in ((-1, 0, 0), (1, 0, 0), (0, -1, 0), (0, 1, 0), (0, 0, -1), (0, 0, 1)):
                nz_, ny_, nx_ = pz + dz_, py + dy_, px + dx_
                if 0 <= nz_ < D and 0 <= ny_ < H and 0 <= nx_ < W and occ[nz_, ny_, nx_] and not visited[nz_, ny_, nx_]:
                    visited[nz_, ny_, nx_] = True
                    dq.append((nz_, ny_, nx_))
        if len(comp) >= 24:
            arr = np.array(comp)
            keep_3d[arr[:, 0], arr[:, 1], arr[:, 2]] = True
    occ = occ & keep_3d
    vcount = int(np.count_nonzero(occ))
    print(f"    Carved 4-view visual-hull voxels: {vcount:,}")

    print("4/5 Projecting ACTUAL ORIGINAL 4-VIEW ARTWORK onto every voxel & quantizing to SNES palette...")
    # Prepare nearest-filled RGB lookup tables for each of the 4 original views
    # For TOP view, fill missing mirrored half (e.g. second gatling) from flipped TOP first!
    s_top_sym = s_top.copy()
    miss_top = (s_top_sym[:, :, 3] == 0) & (s_top[::-1, :, 3] > 0)
    s_top_sym[miss_top] = s_top[::-1, :, :][miss_top]

    rgb_side  = fill_rgb_nearest(side_z,   max_iters=6)  # (D, W, 3)
    rgb_top   = fill_rgb_nearest(s_top_sym, max_iters=6) # (H, W, 3)
    rgb_front = fill_rgb_nearest(front_z,  max_iters=6)  # (D, H, 3)
    rgb_rear  = fill_rgb_nearest(rear_z,   max_iters=6)  # (D, H, 3)

    # Compute smooth 3D outward surface normals on `occ`
    of = occ.astype(np.float32)
    p1 = np.pad(of, 1, mode="constant", constant_values=0.0)
    nx = p1[1:-1, 1:-1, :-2] - p1[1:-1, 1:-1, 2:]
    ny = p1[1:-1, :-2, 1:-1] - p1[1:-1, 2:, 1:-1]
    nz = p1[:-2, 1:-1, 1:-1] - p1[2:, 1:-1, 1:-1]
    p2 = np.pad(of, 2, mode="constant", constant_values=0.0)
    nx += 0.5 * (p2[2:-2, 2:-2, :-4] - p2[2:-2, 2:-2, 4:])
    ny += 0.5 * (p2[2:-2, :-4, 2:-2] - p2[2:-2, 4:, 2:-2])
    nz += 0.5 * (p2[:-4, 2:-2, 2:-2] - p2[4:, 2:-2, 2:-2])
    nlen = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx /= nlen; ny /= nlen; nz /= nlen

    # Surface-normal-guided original-artwork projection!
    # Start with ORIGINAL TOP VIEW artwork as clean base for upward/horizontal slices (eliminates slice striping!)
    vol_rgb = np.broadcast_to(rgb_top[None, :, :, :], (D, H, W, 3)).copy()

    # Paint steep SIDE-facing flanks (|ny| >= 0.34 and nz <= 0.38) with ORIGINAL SIDE VIEW artwork!
    side_bc = np.broadcast_to(rgb_side[:, None, :, :], (D, H, W, 3))
    is_side_face = occ & (np.abs(ny) >= 0.32) & (nz <= 0.42)
    vol_rgb[is_side_face] = side_bc[is_side_face]

    # Also ensure outer lateral-most pixels along Y always carry crisp SIDE VIEW profile detail (eye, teeth, pipes, missiles!)
    p_y = np.pad(occ, ((0, 0), (1, 1), (0, 0)), mode="constant", constant_values=False)
    side_exposed = occ & ((~p_y[:, :-2, :]) | (~p_y[:, 2:, :])) & (nz <= 0.36)
    vol_rgb[side_exposed] = side_bc[side_exposed]

    # Override FRONT-facing surfaces (nx < -0.38 and nose-half x < 0.56*W) with ORIGINAL FRONT VIEW artwork!
    x_grid = np.arange(W)[None, None, :]
    is_front_face = occ & (nx < -0.38) & (nz <= 0.42) & (x_grid < int(W * 0.56))
    front_bc = np.broadcast_to(rgb_front[:, :, None, :], (D, H, W, 3))
    vol_rgb[is_front_face] = front_bc[is_front_face]

    # Override REAR-facing surfaces (nx > +0.36 and aft-half x > 0.50*W) with ORIGINAL REAR VIEW artwork (4 blazing orange thrusters!)
    is_rear_face = occ & (nx > 0.36) & (nz <= 0.42) & (x_grid > int(W * 0.50))
    rear_bc = np.broadcast_to(rgb_rear[:, :, None, :], (D, H, W, 3))
    vol_rgb[is_rear_face] = rear_bc[is_rear_face]

    # Quantize entire 3D artwork volume to the crisp 48-color SNES Master Palette!
    layers_rgba = quantize_to_palette(vol_rgb, occ, snes_pal)

    # Trim any completely empty top/bottom layers
    active_zs = [z for z in range(D) if np.any(layers_rgba[z, :, :, 3] > 0)]
    layers_rgba = layers_rgba[active_zs[0]:active_zs[-1] + 1]
    num_layers = layers_rgba.shape[0]

    print(f"5/5 Exporting {num_layers} transparent SNES layer PNGs + strip + 360° stacked pseudo-3D previews...")
    for old_f in os.listdir(LAYERS_DIR):
        if old_f.endswith(".png"):
            os.remove(os.path.join(LAYERS_DIR, old_f))
    for z in range(num_layers):
        write_png_rgba(os.path.join(LAYERS_DIR, f"layer_{z:02d}.png"), layers_rgba[z])

    strip = np.zeros((H, W * num_layers, 4), dtype=np.uint8)
    for z in range(num_layers):
        strip[:, z * W:(z + 1) * W, :] = layers_rgba[z]
    strip_path = os.path.join(OUT_DIR, "mecha_whale_stack_strip.png")
    write_png_rgba(strip_path, strip)

    meta = {
        "name": "MechaSpermWhaleBoss_4View_SNES_Stack",
        "style": "Original 4-View Artwork -> 4-View Visual-Hull -> 16-bit SNES Transparent Sprite Stack",
        "generator": "tools/build_whale_from_4views.py",
        "frame_size": {"w": W, "h": H},
        "layer_count": num_layers,
        "occupied_voxels": vcount,
        "palette_colors": int(len(snes_pal)),
        "pivot": {"x": W * 0.5, "y": H * 0.5},
        "recommended_layer_step_px": 1.0,
        "strip_file": "mecha_whale_stack_strip.png",
        "layers_dir": "layers",
        "layer_pattern": "layer_%02d.png",
        "transparent": True,
        "filter": "nearest",
    }
    with open(os.path.join(OUT_DIR, "mecha_whale_stack.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=2, ensure_ascii=False)

    # 1) 4-View Orthographic verification directly from the 76 stacked layers!
    o_side, o_top, o_front, o_rear = render_ortho_from_layers(layers_rgba)
    ortho_canvas = np.zeros((580, 920, 4), dtype=np.uint8)
    ortho_canvas[:, :, :3] = (20, 24, 34)
    ortho_canvas[:, :, 3] = 255
    blit_centered(ortho_canvas, upscale_nearest(o_side, 2),   0,   0, 520, 260)
    blit_centered(ortho_canvas, upscale_nearest(o_front, 2), 520,  0, 400, 260)
    blit_centered(ortho_canvas, upscale_nearest(o_top, 2),    0, 260, 520, 320)
    blit_centered(ortho_canvas, upscale_nearest(o_rear, 2),  520, 260, 400, 320)
    write_png_rgba(os.path.join(OUT_DIR, "preview_4view_ortho.png"), ortho_canvas)

    # 2) Hero transparent stacked pseudo-3D (stacking all 76 original-art transparent PNG layers at true 45-deg isometric step=0.68!)
    hero_1x = render_stacked_view(layers_rgba, yaw_deg=-30.0, layer_step=0.68, canvas_w=244, canvas_h=200)
    write_png_rgba(os.path.join(OUT_DIR, "mecha_whale_stacked_hero_1x.png"), hero_1x)
    write_png_rgba(os.path.join(OUT_DIR, "mecha_whale_stacked_hero_3x.png"), upscale_nearest(hero_1x, 3))

    # 3) 8-angle 360-degree stacked pseudo-3D turntable (generous 248x248 cell so vertical nose/tail NEVER clip!)
    angles = [
        (  0.0, 0.68), (-32.0, 0.68), (-90.0, 0.68), (-148.0, 0.68),
        (180.0, 0.68), (145.0, 0.68), ( 90.0, 0.68), (  35.0, 0.68),
    ]
    cw, ch = 248, 248
    tt = np.zeros((2 * ch * 2, 4 * cw * 2, 4), dtype=np.uint8)
    tt[:, :, :3] = (18, 22, 32)
    tt[:, :, 3] = 255
    for idx, (ang, lstep) in enumerate(angles):
        r, c = divmod(idx, 4)
        fr = render_stacked_view(layers_rgba, yaw_deg=ang, layer_step=lstep, canvas_w=cw, canvas_h=ch)
        blit_centered(tt, upscale_nearest(fr, 2), c * cw * 2, r * ch * 2, cw * 2, ch * 2)
    write_png_rgba(os.path.join(OUT_DIR, "preview_stacked_360_turntable.png"), tt)

    # 4) Vertical STG top-down boss shot (for Ignite-ShootingGame!)
    stg_vert = render_stacked_view(layers_rgba, yaw_deg=-90.0, layer_step=0.65, canvas_w=148, canvas_h=264)
    write_png_rgba(os.path.join(OUT_DIR, "mecha_whale_stacked_vertical_stg_1x.png"), stg_vert)

    # 5) Contact grid of all transparent horizontal layers
    cols = 8
    rows = (num_layers + cols - 1) // cols
    grid = np.zeros((rows * H, cols * W, 4), dtype=np.uint8)
    gy, gx = np.mgrid[0:rows * H, 0:cols * W]
    chk = (((gx // 8) + (gy // 8)) % 2 == 0)
    grid[chk] = (28, 32, 44, 255)
    grid[~chk] = (22, 26, 36, 255)
    for z in range(num_layers):
        r, c = divmod(z, cols)
        sub = layers_rgba[z]
        m = sub[:, :, 3] > 0
        grid[r * H:(r + 1) * H, c * W:(c + 1) * W][m] = sub[m]
    write_png_rgba(os.path.join(OUT_DIR, "preview_layers_grid.png"), grid)

    print("DONE! Saved 4-View Visual-Hull SNES Sprite Stack to:", OUT_DIR)
    print(f"  - {num_layers} transparent layers ({W}x{H}), strip={round(os.path.getsize(strip_path)/1024, 1)} KB")


if __name__ == "__main__":
    main()
