# Star jasmine, 40 cm across: white pinwheel flowers with five twisted petals and yellow throats, sprinkled over dark glossy leaves
bloom = 0.55       # how many flowers
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(3):
        s = 1801 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.85 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.42 * sin(3.1416 * clamp(q, 0, 1) ** 0.9) ** 0.75
                        e = (wide - abs(v))
                        k = q * 6 - abs(v) * 5
                        w = max(smoothstep(abs(v), 0.035, 0.012), 0.7 * smoothstep(abs(k - round(k)), 0.13, 0.04))
                        if q < 0.02 or q > 1:
                            e = 0
                        if e > 0:
                            z = 0.1 + 0.22 * lay + 0.7 * 0.22 * rnd(a, b, s + 9) + zz + 0.1 * (rnd(a, b, s + 8) - 0.4) * u - 0.1 * abs(v)
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
    return best, me, ve
@pixel(units=5, out="h id vein")
def flowers(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(2):
        s = 1831 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 0.12 + 0.68 * bloom * smoothstep(noise(i + 0.5, j + 0.5, 3, 3, 1830), -0.4, 0.3):
                    dx, dy = px - i - 0.5 - 0.8 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.8 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.46 + 0.1 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u) + 0.9 * q
                        k = round(th / 1.2566)
                        tt = th - 1.2566 * k
                        lu, lv = q * cos(tt), q * sin(tt) - 0.16 * q * q
                        e = min(0.05 + 0.42 * q * smoothstep(q, 0.98, 0.7) - abs(lv) + 0.12 * smoothstep(q, 0.3, 0), 1 - q)
                        w = smoothstep(q, 0.17, 0.08)
                        zz = 0.35 * lv + 0.1 * q - 0.2 * w
                        if e > 0:
                            z = 0.1 + 0.25 * lay + 0.7 * 0.25 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
    return best, me, ve
w    = flowers()
wr   = tile_random(w.id, seed=1840).value
f    = foliage()
r    = tile_random(f.id, seed=1851).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1853)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1854)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp(r, [(0, "#23451f"), (0.6, "#386428"), (1, "#5f8a3a")])
col  = mix(col, "#c2cf98", f.vein * 0.4) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.22 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.04 * (0.5 + depth), tile_size=0.4, base=base, layers=[
    layer("flowers", surface(albedo=mix(mix("#dcdccb", "#f0eee6", 0.5 * wr + 0.5 * d.tone), "#d3a634", w.vein), roughness=0.5, height=0.6 + 0.4 * w.h), mask=w.h.smoothstep(0.02, 0.08), height=replace(level=0, scale=1)),
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
