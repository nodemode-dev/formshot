# Holly hedge, 40 cm across: leathery dark leaves with a mirror gloss, wavy edges drawn out to spines, clusters of scarlet berries
berries = 0.5      # berry clusters
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(3):
        s = 1161 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 24) % 6, (j + 24) % 6
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.85 + 0.25 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        k = q * 4.5 + 0.2
                        g = k - floor(k)
                        wide = 0.6 * sin(3.1416 * clamp(q, 0, 1) ** 0.95) ** 0.6 * (1 - 0.52 * sin(3.1416 * g) ** 0.8)
                        e = wide - abs(v)
                        w = max(smoothstep(abs(v), 0.045, 0.015), 0.35 * smoothstep(abs(g - 0.5 - 0.0) - 0.5 + abs(v) * 0.3, -0.12, 0))
                        if q < 0.01 or q > 0.99:
                            e = 0
                        if e > 0:
                            z = 0.1 + 0.24 * lay + 0.7 * 0.24 * rnd(a, b, s + 9) + zz + 0.14 * sin(3.1416 * g) * abs(v) * 2 - 0.12 * abs(v) + 0.05 * u
                            if z > best:
                                best, me, ve = z, 1 + a + 6 * b + 36 * lay, w
    return best, me, ve
@pixel(units=9, out="z who")
def fruit(x, y):
    best, me = 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a, b = (i + 9) % 9, (j + 9) % 9
            if noise(i + 0.5, j + 0.5, 2.2, 2.2, 1190) > 0.45 - 0.55 * berries:
                r = hypot(x - i - 0.25 - 0.5 * rnd(a, b, 1191), y - j - 0.25 - 0.5 * rnd(a, b, 1192)) / 0.4
                if r < 1:
                    k = sqrt(1 - r * r) + 0.25 * rnd(a, b, 1193)
                    if k > best:
                        best, me = k, 1 + a + 9 * b
    return best, me
b    = fruit()
f    = foliage()
r    = tile_random(f.id, seed=1201).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1203)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1204)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp(r, [(0, "#1f3d24"), (0.5, "#2c5530"), (0.85, "#3f6e3a"), (1, "#6f8f45")])
col  = mix(col, "#a9bd7c", f.vein * 0.4) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.16 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.045 * (0.5 + depth), tile_size=0.4, base=base, layers=[
    layer("berries", surface(albedo=mix("#8a1612", "#c92a1c", 0.5 * tile_random(b.who, seed=1195).value + 0.5 * d.tone), roughness=0.18, height=0.62 + 0.42 * b.z), mask=b.z.smoothstep(0.02, 0.1), height=replace(level=0, scale=1)),
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
