# Coleus, 35 cm across: velvety saw-toothed leaves, magenta hearts running through burgundy into a lime-green frill
lime = 0.45        # width of the lime frill
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein rel")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_rel = 0
    for lay in range(3):
        s = 2541 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.65 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.65 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.95 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.56 * sin(3.1416 * clamp(q, 0, 1) ** 0.8) ** 0.75
                        e = (wide - abs(v)) + 0.05 * abs(sin(q * 30 + 0.6 * v)) - 0.02
                        k = q * 6 - abs(v) * 5
                        w = max(smoothstep(abs(v), 0.035, 0.012), 0.7 * smoothstep(abs(k - round(k)), 0.13, 0.04))
                        if q < 0.02 or q > 1:
                            e = 0
                        rel = 1 - e / 0.55
                        zz = -0.25 * abs(v) + 0.07 * (0.5 - abs(k - round(k))) - 0.12 * u * u
                        if e > 0:
                            z = 0.1 + 0.25 * lay + 0.7 * 0.25 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_rel = rel + 0.1 * noise(x, y, 0.2, 0.2, 2559)
    return best, me, ve, q_rel
f    = foliage()
r, s = tile_random(f.id, seed=2561).value, tile_random(f.id, seed=2562).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=2563)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=2564)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(mix("#c23a7a", "#e0709c", s), mix("#5c1a34", "#7c2440", r), f.rel.smoothstep(0.35, 0.62)), mix("#8fae35", "#b9cf55", d.tint), f.rel.smoothstep(0.98 - 0.42 * lime, 1.02 - 0.38 * lime))
col  = mix(col, "#e08cae", f.vein * 0.4) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.85)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.62 + 0.1 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.045 * (0.5 + depth), tile_size=0.35, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
