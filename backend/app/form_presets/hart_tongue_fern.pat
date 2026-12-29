# Hart's tongue fern, 60 cm across: undivided glossy straps with rippled edges and a strong midrib, crowded in the wet of a shady bank
ripple = 0.5       # rippling of the edge
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein brown")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_brown = 0
    for lay in range(5):
        s = 1521 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 1.5708 + 2.4 * (rnd(a, b, s + 3) - 0.5), 1.05 + 0.1 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    v = v + (rnd(a, b, s + 6) - 0.5) * 0.5 * u * u + 0.05 * sin(3 * u)
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wv = sin(u * 26 + 6 * rnd(a, b, s + 6) + (1.5 if v > 0 else 0))
                        wide = 0.17 * min(1, 9 * q) * min(1, 5 * (1 - q)) ** 0.7 * (1 + 0.12 * wv * ripple)
                        e = (wide - abs(v)) * 3
                        k = u * 30 - 14 * abs(v)
                        w = max(smoothstep(abs(v), 0.022, 0.008), 0.25 * smoothstep(abs(k - round(k)), 0.25, 0.05))
                        if q < 0.02:
                            e = 0
                        zz = ripple * 0.5 * wv * abs(v) * 2 + 0.5 * abs(v)
                        if e > 0:
                            z = 0.1 + 0.16 * lay + 0.7 * 0.16 * rnd(a, b, s + 9) + zz + -0.15 * u * u
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_brown = smoothstep(noise(x, y, 0.5, 0.5, 1540), 0.35, 0.6) * smoothstep(q, 0.6, 1)
    return best, me, ve, q_brown
f    = foliage()
r    = tile_random(f.id, seed=1551).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1553)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1554)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#2d5a22"), (0.5, "#4a822c"), (1, "#7aa63f")]), "#8a6a3a", f.brown * 0.7)
col  = mix(col, "#a3b56a", f.vein * 0.5) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.85)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1a1b12", "#373322", g), col, on), roughness=mix(0.92, 0.26 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.07 * (0.5 + depth), tile_size=0.6, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
