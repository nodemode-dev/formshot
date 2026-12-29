# Boston ivy, 1.2 m across: broad three-pointed leaves laid over each other like roof tiles, all hanging the same way, reddening from the edges
red = 0.3          # autumn red coming in
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h id vein rim")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_rim = 0
    for lay in range(3):
        s = 1621 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 24) % 6, (j + 24) % 6
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.55 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.55 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 1.5708 + 0.5 * (rnd(a, b, s + 3) - 0.5), 0.8 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u + 0.35, v)
                        th = atan2(v, u + 0.35)
                        at = abs(th)
                        far = 0.6 + 0.72 * max(1 - at / 0.62, 0) ** 1.3 + 0.62 * max(1 - abs(at - 1.05) / 0.5, 0) ** 1.4 + 0.12 * smoothstep(at, 1.3, 2.4)
                        far = far * (1 - 0.35 * smoothstep(at, 2.6, 3.14)) + 0.03 * sin(at * 22)
                        e = far - q
                        w = max(max(smoothstep(at, 0.05, 0.015), smoothstep(abs(at - 1.05), 0.05, 0.015)), 0.5 * smoothstep(abs(at - 2.0), 0.05, 0.015)) * smoothstep(q, 0.02, 0.15)
                        k = q * 7 - 4 * min(at, abs(at - 1.05))
                        w = max(w, 0.45 * smoothstep(abs(k - round(k)), 0.12, 0.03))
                        zz = -0.12 * q + 0.1 * u
                        if e > 0:
                            z = 0.1 + 0.22 * lay + 0.7 * 0.22 * rnd(a, b, s + 9) + zz + 0.1 * (rnd(a, b, s + 8) - 0.5) * v
                            if z > best:
                                best, me, ve = z, 1 + a + 6 * b + 36 * lay, w
                                q_rim = smoothstep(e, 0.35, 0)
    return best, me, ve, q_rim
f    = foliage()
r, s = tile_random(f.id, seed=1651).value, tile_random(f.id, seed=1652).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1653)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1654)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#2f5a25"), (0.5, "#477a2d"), (1, "#6f9b3c")]), mix("#7c1f22", "#b5432a", s), ((r + f.rim * 0.5) * red * 1.6 - 0.25).clamp())
col  = mix(col, "#b9c98a", f.vein * 0.35) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.22 + 0.14 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.07 * (0.5 + depth), tile_size=1.2, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
