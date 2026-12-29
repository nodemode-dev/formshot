# Metal shake roof, 2 m across: stamped steel panels that copy split wooden shakes, crisp grain, hemmed edges and coffee-brown baked paint
dirt = 0.25        # dust
gloss = 0.4        # shine of the paint
@pixel(units=12, out="h1 id edge")
def lay(x, y):
    best, me, ed = -9, 0, 0
    r = y * 0.666667
    for k in range(3):
        j = floor(r) - k
        jj = (j + 8) % 8
        n = 9 + floor(4 * rnd(jj, 1, 11))
        u = (x / 12 + rnd(jj, 2, 11)) * n
        i = floor(u)
        lo = i + 0.4 * (rnd((i + n) % n, jj, 12) - 0.5)
        hi = i + 1 + 0.4 * (rnd((i + 1) % n, jj, 12) - 0.5)
        if u < lo:
            i, hi, lo = i - 1, lo, i - 1 + 0.4 * (rnd((i - 1 + n) % n, jj, 12) - 0.5)
        elif u >= hi:
            i, lo, hi = i + 1, hi, i + 2 + 0.4 * (rnd((i + 2) % n, jj, 12) - 0.5)
        ii = (i + 2 * n) % n
        s = 12 / n
        wob = 0.0 * fbm(x, y, 0.6, 0.6, 40 + jj, 5, 0.6)
        f = r - j
        foot = 1.12 + 0.30 * (rnd(ii, jj, 13) - 0.5) + 0.0 * (rnd(ii, jj, 14) - 0.5) * (u - lo)
        e = min(min(u - lo, hi - u) * s - 0.02, (foot - f) * 1.5) + wob
        if e > 0:
            h = 0.4 * f + 0.12 * rnd(ii, jj, 15) + 0.06 * smoothstep(e, 0, 0.06) + 0.12 * (rnd(ii, jj, 16) - 0.5) * (u - lo)
            if h > best:
                best, me, ed = h, 1 + ii + 40 * jj, smoothstep(e, 0.09, 0)
    return max(best, 0), me, ed
w    = lay()
own  = tile_random(w.id, seed=1541).value
gr   = warp(aniso_noise(scale=(90, 5), octaves=4, gain=0.65, seed=1542), amount=0.006, freq=6, seed=1543)
soft = fbm(freq=5, octaves=8, gain=0.65, seed=1544)
d    = fine_detail(size=0.02, specks=0.5, pits=0.1, seed=1545)
wall = mix("#4e3b31", "#6f5747", 0.5 * own + 0.5 * gr) * (0.7 + 0.6 * d.tone)
wall = mix(wall, "#a3785c", 0.4 * w.edge)
wall = mix(wall, "#a79b89", dirt * soft.smoothstep(0.42, 0.75) * 0.8)
material(relief=0.03, tile_size=2, base=surface(albedo=wall, roughness=0.62 - 0.35 * gloss + 0.25 * soft, height=w.h1 + 0.12 * gr))
