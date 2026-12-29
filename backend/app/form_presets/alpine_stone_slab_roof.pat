# Alpine stone slab roof, 3 m across: heavy rough gneiss slabs piled in broken rows on a mountain hut, thick split edges, silver mica and green lichen
lichen = 0.5       # map lichen
shades = 0.6       # how much the slabs differ
@pixel(units=8, out="h1 id edge")
def lay(x, y):
    best, me, ed = -9, 0, 0
    r = y * 0.75
    for k in range(3):
        j = floor(r) - k
        jj = (j + 6) % 6
        n = 4 + floor(3 * rnd(jj, 1, 11))
        u = (x / 8 + rnd(jj, 2, 11)) * n
        i = floor(u)
        lo = i + 0.7 * (rnd((i + n) % n, jj, 12) - 0.5)
        hi = i + 1 + 0.7 * (rnd((i + 1) % n, jj, 12) - 0.5)
        if u < lo:
            i, hi, lo = i - 1, lo, i - 1 + 0.7 * (rnd((i - 1 + n) % n, jj, 12) - 0.5)
        elif u >= hi:
            i, lo, hi = i + 1, hi, i + 2 + 0.7 * (rnd((i + 2) % n, jj, 12) - 0.5)
        ii = (i + 2 * n) % n
        s = 8 / n
        wob = 0.16 * fbm(x, y, 0.4, 0.4, 40 + jj, 5, 0.6)
        f = r - j
        foot = 1.12 + 0.30 * (rnd(ii, jj, 13) - 0.5) + 0.35 * (rnd(ii, jj, 14) - 0.5) * (u - lo)
        e = min(min(u - lo, hi - u) * s - 0.02, (foot - f) * 1.333) + wob
        if e > 0:
            h = 0.5 * f + 0.12 * rnd(ii, jj, 15) + 0.06 * smoothstep(e, 0, 0.06) + 0.12 * (rnd(ii, jj, 16) - 0.5) * (u - lo)
            if h > best:
                best, me, ed = h, 1 + ii + 40 * jj, smoothstep(e, 0.09, 0)
    return max(best, 0), me, ed
w    = lay()
own  = tile_random(w.id, seed=1501).value
d    = fine_detail(id=w.id, size=0.05, specks=0.45, pits=0.35, seed=1502)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1503)
wall = ramp((own + 0.3 * (soft - 0.5)).clamp(), [(0, "#6f716c"), (0.25, "#84857e"), (0.5, "#5c605f"), (0.75, "#8f897b"), (1, "#76706a")]) * (0.5 + d.tone)
split = broken_plates(size=0.16, smallest=0.01, stretch=2, angle=80, tilt=0.6, amount=0.6, seed=1504)
wall = wall * (1 + shades * 0.7 * (own - 0.5)) * (0.8 + 0.4 * split.height)
wall = mix(wall, "#a5a298", 0.3 * w.edge)
lich = colonies(size=0.022, amount=0.55 * lichen, levels=3, form="rosette", porosity=0.35, grain=0.005, seed=1505)
wall = mix(wall, mix("#7f8a4f", "#b7bd7f", lich.interior), 0.85 * lich.mask)
material(relief=0.075, tile_size=3, base=surface(albedo=wall, roughness=0.86, height=w.h1 + 0.16 * split.height + 0.05 * soft + 0.02 * d.height))
