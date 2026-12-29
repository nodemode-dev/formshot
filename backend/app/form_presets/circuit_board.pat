# Circuit board, 12 cm across: green solder mask over traces that turn at right angles and 45 degrees, tinned vias, chips and white print
@pixel(units=32, out="trace pad chip print")
def board(x, y):
    tr, pd = 9, 9
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 32) % 32, (j + 32) % 32
            cx, cy = i + 0.5, j + 0.5
            q = rnd(u, v, 1)
            lane = rnd(floor(u / 4), v, 7)
            if lane > 0.35:
                d, t = line(x, y, cx, cy, cx + 1, cy)
                tr = min(tr, d)
            if rnd(u, floor(v / 4), 8) > 0.55:
                d, t = line(x, y, cx, cy, cx, cy + 1)
                tr = min(tr, d)
            if q > 0.88:
                d, t = line(x, y, cx, cy, cx + 1, cy + 1)
                tr = min(tr, d)
            if rnd(u, v, 2) > 0.8:
                pd = min(pd, hypot(x - cx, y - cy))
    bx, by = x - 16 * floor(x / 16), y - 16 * floor(y / 16)
    k = floor(x / 16) + 2 * floor(y / 16)
    w, h = 2.5 + 2 * rnd(k, 1, 9), 2.5 + 1.5 * rnd(k, 2, 9)
    c = -box(bx - 8, by - 8, w, h, 0.15)
    chip = smoothstep(c, 0, 0.12)
    legs = 0
    a = by - floor(by)
    if abs(by - 8) < h - 0.2 and abs(bx - 8) > w and abs(bx - 8) < w + 0.9:
        legs = smoothstep(abs(a - 0.5), 0.3, 0.22)
    pr = smoothstep(abs(c + 1.35), 0.09, 0.05) * (hypot(bx - 8 + w, by - 8 + h) > 1.6)
    return smoothstep(tr, 0.17, 0.12) * (c < -1), max(smoothstep(pd, 0.33, 0.28) * (c < -1), legs), chip, pr
b    = board()
hole = 0.4         # dust and flux
fine = fbm(freq=100, octaves=3, gain=0.8, seed=1)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=2)
mask = mix("#0f4a2c", "#2b7f4c", b.trace * 0.8 + 0.2 * fine)
mask = mix(mix(mask, "#8d8a72", soft.smoothstep(0.55, 0.8) * hole * 0.4), "#e6e8e0", b.print * 0.9)
tin  = b.pad.threshold(0.5)
col  = mix(mix(mask, mix("#c0c2c2", "#e2e2de", fine), tin), mix("#28292b", "#3a3b3d", fine), b.chip)
material(relief=0.012, tile_size=0.12, base=surface(albedo=col, metallic=tin * (1 - b.chip.threshold(0.5)), roughness=0.3 + 0.1 * fine - 0.08 * tin + 0.25 * b.chip, height=0.12 + 0.05 * b.trace + 0.1 * b.pad + 0.85 * b.chip + 0.01 * fine))
