# Old German slate roof, 1.5 m across: round-backed slates of falling size laid in rising rows, each like the blade of a hatchet, blue-black Mosel slate
lichen = 0.25      # lichen spots
shades = 0.5       # how much the slates differ
@pixel(units=8, out="h1 id edge")
def lay(x, y):
    best, me, ed = -9, 0, 0
    r = (y + 0.2 * x) * 1.25
    for k in range(6):
        j = floor(r) + (k % 2) - 1
        u = x + 0.5 * j - floor(k / 2) + 1
        i = floor(u)
        a = u - i + floor(k / 2) - 1
        f = r - j
        xc = i + 0.5 - 0.5 * j
        yc = 0.8 * j + 0.4 - 0.2 * xc
        cell = 1 + round(xc * 2 + 160) % 16 + 16 * (round(yc * 10 + 800) % 80)
        e = min(min(1.35 - f, 1.18 - a), f + 0.5)
        c = hypot(max(a - 0.45, 0) / 0.73, max(f - 0.45, 0) / 0.90)
        e = min(e, (1 - c) * 0.7)
        e = min(e, a + 0.05 + 0.12 * f)
        if e > 0:
            h = 0.30 * f + 0.22 * a + 0.05 * rnd(cell, 1, 5) + 0.04 * smoothstep(e, 0, 0.03)
            if h > best:
                best, me, ed = h, cell, smoothstep(e, 0.05, 0)
    return max(best, 0), me, ed
w    = lay()
own  = tile_random(w.id, seed=1481).value
d    = fine_detail(id=w.id, size=0.03, specks=0.45, pits=0.35, seed=1482)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1483)
wall = ramp((own + 0.3 * (soft - 0.5)).clamp(), [(0, "#3b434c"), (0.25, "#4b545e"), (0.5, "#5a6570"), (0.75, "#454a52"), (1, "#68727b")]) * (0.5 + d.tone)
wall = wall * (1 + shades * 0.7 * (own - 0.5))
lam  = aniso_noise(scale=(30, 14), octaves=5, gain=0.65, seed=1484)
wall = mix(wall, "#8d979f", 0.4 * w.edge)
lich = colonies(size=0.022, amount=0.55 * lichen, levels=3, form="rosette", porosity=0.35, grain=0.005, seed=1485)
wall = mix(wall, mix("#8c927c", "#c2c0a4", lich.interior), 0.85 * lich.mask)
material(relief=0.02, tile_size=1.5, base=surface(albedo=wall, roughness=0.5 + 0.25 * lam, height=w.h1 + 0.05 * lam + 0.02 * d.height))
