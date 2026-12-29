# Fallen oak leaves, 50 cm across: tan and brown round-lobed leaves, dry and cupped, lying on dark leaf mould
dry = 0.6          # how pale and dry
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(3):
        s = 1061 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.65 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.65 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.86 + 0.24 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.56 * sin(3.1416 * clamp(q * 1.03, 0, 1) ** 1.25) ** 0.75 * (0.5 + 0.5 * sqrt(abs(cos(3.1416 * (q * 4.2 - 0.25 * abs(v) + 0.1 * rnd(a, b, s + 6) + 0.12 * (1 if v > 0 else 0))))))
                        e = wide - abs(v)
                        k = q * 4.2 - 0.6 * abs(v) + 0.1 * rnd(a, b, s + 6) + 0.12 * (1 if v > 0 else 0)
                        w = max(smoothstep(abs(v), 0.03, 0.01), 0.7 * smoothstep(abs(k - round(k)), 0.07, 0.02))
                        if q < 0.13:
                            e, zz = 0.05 - 2 * abs(v), 0.02
                        if e > 0:
                            z = 0.1 + 0.24 * lay + 0.7 * 0.24 * rnd(a, b, s + 9) + zz + 0.16 * (rnd(a, b, s + 8) - 0.25) * (abs(v) * 1.6 + 0.4 * u * u) + 0.04 * w
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
    return best, me, ve
f    = foliage()
r, s = tile_random(f.id, seed=1091).value, tile_random(f.id, seed=1092).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1093)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1094)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp((0.65 * r + 0.35 * dry * s + 0.1 * dry).clamp(), [(0, "#4d3421"), (0.3, "#7a5432"), (0.6, "#a3784a"), (0.85, "#b8935f"), (1, "#c9ab7c")])
col  = mix(col, "#d9c093", f.vein * 0.45) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f1812", "#40301f", g), col, on), roughness=mix(0.92, 0.62 + 0.15 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.035 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
