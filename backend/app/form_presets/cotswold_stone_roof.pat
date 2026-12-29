# Cotswold stone roof, 2.4 m across: split limestone slates of every width in uneven rows, honey and grey, crusted with orange and white lichen
lichen = 0.5       # lichen
moss = 0.25        # moss under the edges
@pixel(units=10, out="h1 id edge")
def lay(x, y):
    best, me, ed = -9, 0, 0
    r = y * 1.1
    for k in range(3):
        j = floor(r) - k
        jj = (j + 11) % 11
        n = 7 + floor(6 * rnd(jj, 1, 11))
        u = (x / 10 + rnd(jj, 2, 11)) * n
        i = floor(u)
        lo = i + 0.5 * (rnd((i + n) % n, jj, 12) - 0.5)
        hi = i + 1 + 0.5 * (rnd((i + 1) % n, jj, 12) - 0.5)
        if u < lo:
            i, hi, lo = i - 1, lo, i - 1 + 0.5 * (rnd((i - 1 + n) % n, jj, 12) - 0.5)
        elif u >= hi:
            i, lo, hi = i + 1, hi, i + 2 + 0.5 * (rnd((i + 2) % n, jj, 12) - 0.5)
        ii = (i + 2 * n) % n
        s = 10 / n
        wob = 0.05 * fbm(x, y, 0.5, 0.5, 40 + jj, 5, 0.6)
        f = r - j
        foot = 1.12 + 0.30 * (rnd(ii, jj, 13) - 0.5) + 0.12 * (rnd(ii, jj, 14) - 0.5) * (u - lo)
        e = min(min(u - lo, hi - u) * s - 0.02, (foot - f) * 0.9091) + wob
        if e > 0:
            h = 0.36 * f + 0.12 * rnd(ii, jj, 15) + 0.06 * smoothstep(e, 0, 0.06) + 0.12 * (rnd(ii, jj, 16) - 0.5) * (u - lo)
            if h > best:
                best, me, ed = h, 1 + ii + 40 * jj, smoothstep(e, 0.09, 0)
    return max(best, 0), me, ed
w    = lay()
own  = tile_random(w.id, seed=1491).value
d    = fine_detail(id=w.id, size=0.03, specks=0.45, pits=0.35, seed=1492)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1493)
wall = ramp((own + 0.3 * (soft - 0.5)).clamp(), [(0, "#a08c68"), (0.25, "#b5a27e"), (0.5, "#8f7f64"), (0.75, "#b89a6a"), (1, "#99917f")]) * (0.5 + d.tone)
lich = colonies(size=0.022, amount=0.55 * lichen, levels=3, form="rosette", porosity=0.35, grain=0.005, seed=1495)
wall = mix(wall, mix("#b5b09c", "#d5cfb8", lich.interior), 0.85 * lich.mask)
or1  = colonies(size=0.012, amount=0.35 * lichen, form="rosette", porosity=0.4, seed=1496)
wall = mix(wall, mix("#a8702c", "#cf9b45", or1.interior), 0.8 * or1.mask)
grow = (0.5 * (1 - cavity(w.h1, radius=0.015, strength=6)) + soft - 0.95 + 0.5 * moss).smoothstep(0, 0.08)
wall = mix(wall, mix("#454f22", "#838f45", fbm(freq=110, octaves=4, gain=0.95, seed=1497)), 0.9 * grow)
material(relief=0.035, tile_size=2.4, base=surface(albedo=wall, roughness=0.92, height=w.h1 + 0.06 * soft + 0.03 * d.height + 0.05 * grow))
