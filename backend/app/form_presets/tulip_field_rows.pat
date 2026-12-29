# Tulip field, 1.6 m across: tight rows of open tulips seen from above, one colour to a row, blue-green leaves in the paths
opened = 0.5       # how far the cups are open
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=8, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(3):
        s = 2001 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 32) % 8, (j + 32) % 8
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.75 + 0.3 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.16 * sin(3.1416 * clamp(q, 0, 1) ** 0.7) ** 0.6
                        e = (wide - abs(v)) * 2
                        w = 0.4 * smoothstep(abs(sin(v * 60)), 0.4, 0.05)
                        zz = 0.5 * abs(v)
                        if e > 0:
                            z = 0.1 + 0.12 * lay + 0.7 * 0.12 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 8 * b + 64 * lay, w
    return best, me, ve
@pixel(units=8, out="h id vein row inner")
def flowers(x, y):
    best, me, ve, ro, inn = 0, 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a, b = (i + 16) % 8, (j + 16) % 8
            dx, dy = x - i - 0.35 - 0.3 * rnd(a, b, 2021) - 0.5 * (b % 2), y - j - 0.38 - 0.24 * rnd(a, b, 2022)
            c = 0.44 + 0.1 * rnd(a, b, 2023) + 0.1 * opened
            q, th = hypot(dx, dy) / c, atan2(dy, dx) + 6.2832 * rnd(a, b, 2024)
            for k in range(2):
                t = th + 1.0472 * k
                t = t - 2.0944 * round(t / 2.0944)
                lu, lv = q * cos(t), q * sin(t)
                far = 0.98 - 0.16 * k
                e = 0.56 * sqrt(max(1 - ((lu - 0.42) / (far - 0.42)) ** 2, 0)) * (1 - 0.35 * smoothstep(lu, 0.6, 1)) - abs(lv)
                if lu > far or lu < -0.05:
                    e = 0
                if q < 0.42:
                    e = max(e, 0.1)
                if e > 0:
                    z = 0.25 + 0.6 * smoothstep(lu, 0, 0.75) * (1 - 0.35 * opened * lu) - 0.35 * lv * lv - 0.06 * k * (1 if lu > 0.4 else 0)
                    if z > best:
                        best, me, ro = z, 1 + a + 8 * b, b
                        ve = 0.5 * smoothstep(abs(sin(lv * 34)), 0.5, 0.05) * lu
                        inn = smoothstep(q, 0.4, 0.15)
    return best, me, ve, ro, inn
w    = flowers()
row  = w.row / 7.0
wr   = tile_random(w.id, seed=2030).value
f    = foliage()
r    = tile_random(f.id, seed=2041).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=2043)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=2044)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp(r, [(0, "#3f6648"), (0.6, "#5d8a62"), (1, "#86ab82")])
col  = mix(col, "#a9c4a0", f.vein * 0.3) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#2a2118", "#4d3c2a", g), col, on), roughness=mix(0.92, 0.5 + 0.15 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.11 * (0.5 + depth), tile_size=1.6, base=base, layers=[
    layer("tulips", surface(albedo=mix(ramp(row, [(0, "#b8202a"), (0.13, "#b8202a"), (0.15, "#e2b22e"), (0.27, "#e2b22e"), (0.3, "#d8648a"), (0.41, "#d8648a"), (0.44, "#e9e4d6"), (0.56, "#e9e4d6"), (0.58, "#6f2a62"), (0.7, "#6f2a62"), (0.72, "#d8642a"), (0.84, "#d8642a"), (0.87, "#c23a5a"), (1, "#c23a5a")], interpolation="constant"), "#2f2620", w.inner * 0.75) * (0.75 + 0.25 * wr + 0.25 * w.vein), roughness=0.42, height=0.38 + 0.6 * w.h), mask=w.h.smoothstep(0.02, 0.08), height=replace(level=0, scale=1)),
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
