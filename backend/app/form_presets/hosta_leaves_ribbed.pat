# Hosta leaves, 50 cm across: broad heart-shaped leaves pleated by deep curved ribs, blue-green with a brushed cream edge
edge = 0.45        # width of the cream edge
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein rim")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_rim = 0
    for lay in range(3):
        s = 2401 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 1.5708 + 1.7 * (rnd(a, b, s + 3) - 0.5), 1.0 + 0.16 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    v = v + 0.2 * (rnd(a, b, s + 6) - 0.5) * u * u
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.74 * sin(3.1416 * clamp(q * 0.97 + 0.03, 0, 1) ** 0.72) ** 0.62
                        e = wide - abs(v)
                        g = abs(v) / max(wide, 0.05) * 7
                        f0 = g - floor(g)
                        w = smoothstep(min(f0, 1 - f0), 0.1, 0.02) * smoothstep(q, 0.0, 0.1)
                        zz = 0.11 * sqrt(max(4 * f0 * (1 - f0), 0)) * smoothstep(e, 0, 0.12) - 0.3 * u * u - 0.28 * abs(v)
                        if q > 0.995:
                            e = 0
                        if e > 0:
                            z = 0.1 + 0.26 * lay + 0.7 * 0.26 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_rim = e + 0.12 * noise(x, y, 0.5, 0.12, 2420)
    return best, me, ve, q_rim
f    = foliage()
r, s = tile_random(f.id, seed=2431).value, tile_random(f.id, seed=2432).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=2433)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=2434)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#c9cf8a", "#e3e2b4", s), mix("#3f6a58", "#6a9378", 0.6 * r + 0.4 * d.tint), f.rim.smoothstep(0.02 + 0.3 * edge, 0.06 + 0.3 * edge))
col  = mix(col, "#2f5244", f.vein * 0.4) * (0.5 + 0.55 * f.h.smoothstep(0.1, 1.0)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.45 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.075 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
