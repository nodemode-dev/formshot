# Peacock calathea, 40 cm across: round ivory leaves feathered with dark green ovals big and small along the midrib, like a painted fan
dark = 0.5         # size of the green marks
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein mark")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_mark = 0
    for lay in range(3):
        s = 2511 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 1.0 + 0.16 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.66 * sin(3.1416 * clamp(q, 0, 1) ** 0.86) ** 0.62
                        e = wide - abs(v)
                        rel = abs(v) / max(wide, 0.05)
                        k = q * 9 - 2.6 * abs(v) + 0.5 * (1 if v > 0 else 0)
                        g = k - round(k)
                        odd = 1 if abs(round(k)) % 2 < 0.5 else 0
                        reach = (0.88 if odd > 0 else 0.5) * (0.6 + 0.8 * dark)
                        mark = smoothstep(1 - (g / (0.36 if odd > 0 else 0.26)) ** 2 - ((rel - 0.5 * reach) / (0.5 * reach)) ** 2, 0.0, 0.2)
                        band = smoothstep(abs(rel - 0.9), 0.1, 0.06)
                        w = max(smoothstep(abs(v), 0.03, 0.01), 0.3 * smoothstep(abs(sin(k * 25)), 0.35, 0.0))
                        zz = -0.22 * abs(v) - 0.12 * u * u + 0.04 * cos(6.28 * k)
                        if q > 0.995 or q < 0.01:
                            e = 0
                        if e > 0:
                            z = 0.1 + 0.24 * lay + 0.7 * 0.24 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_mark = max(mark, band * 0.9)
    return best, me, ve, q_mark
f    = foliage()
r, s = tile_random(f.id, seed=2531).value, tile_random(f.id, seed=2532).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=2533)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=2534)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#c3cf96", "#e2e4c4", 0.5 * s + 0.5 * d.tint), mix("#24482a", "#3b6a38", r), f.mark)
col  = mix(col, "#8a9f56", f.vein * 0.45) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.8)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.36 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.045 * (0.5 + depth), tile_size=0.4, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
