# Tissue paper, 50 cm across: thin crinkled sheets in rose, peach and aqua laid over each other, darker where they overlap, soft folds
crinkle = 0.5      # how crinkled
depth = 0.5        # depth of the relief
@pixel(units=8, out="cr cg cb edge n")
def sheets(x, y):
    r, g, b, ee, n = 1, 1, 1, 0, 0
    for k in range(9):
        an = 6.2832 * rnd(k, 1, 25)
        dx, dy = x - 8 * rnd(k, 2, 32), y - 8 * rnd(k, 3, 41)
        dx -= 8 * round(dx / 8)
        dy -= 8 * round(dy / 8)
        a, c = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
        e = min(2.3 - abs(a) + 0.03 * sin(c * 5 + k), 2.1 - abs(c) + 0.03 * sin(a * 6 + k))
        if e > 0:
            q = floor(rnd(k, 4, 49) * 4)
            cr, cg, cb = (0.93, 0.62, 0.7) if q < 0.5 else (0.96, 0.78, 0.6) if q < 1.5 else (0.6, 0.86, 0.86) if q < 2.5 else (0.95, 0.9, 0.7)
            r, g, b, n = r * cr, g * cg, b * cb, n + 1
            ee = max(ee, smoothstep(e, 0.05, 0.0))
    return r, g, b, ee, n
p    = sheets()
fine = fbm(freq=110, octaves=4, gain=0.9, seed=60)
f    = folded(count=(4, 4), fold=0.15, rumple=0.8, crumple=1, stiff=0.8, uneven=1, seed=67)
g    = warp(fbm(freq=9, octaves=5, gain=0.6, mode="ridged", seed=76), amount=0.05, freq=5, octaves=3, seed=84)
material(relief=0.03, tile_size=0.5, base=surface(albedo=(combine(p.cr, p.cg, p.cb) * (0.72 + 0.2 * g + 0.12 * f.crease)).clamp(0.02, 0.86),
    roughness=0.6 + 0.12 * fine, height=(crinkle * (0.6 * f.height + 0.4 * g) + 0.05 * p.n + 0.04 * p.edge) * (0.4 + 1.2 * depth)))
