# Caladium leaves, 50 cm across: paper-thin arrowhead leaves, rose and white between a blood-red net, with a fine green lace round the rim
white = 0.4        # more white, less pink
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein rel")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_rel = 0
    for lay in range(3):
        s = 2481 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.65 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.65 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 1.5708 + 2.6 * (rnd(a, b, s + 3) - 0.5), 0.9 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        th = atan2(v, u + 0.25)
                        q = hypot(u + 0.25, v)
                        at = abs(th)
                        far = 0.62 + 0.62 * max(1 - at / 1.1, 0) ** 1.4 + 0.5 * exp(-((at - 2.55) / 0.35) ** 2)
                        far = far * (1 - 0.75 * smoothstep(at, 2.85, 3.14))
                        rel = q / far
                        e = far - q
                        k = at * 2.6 + 0.3
                        g = abs(k - round(k))
                        w = max(max(smoothstep(at, 0.07, 0.02), smoothstep(abs(at - 2.55), 0.08, 0.025)), smoothstep(g * q, 0.045, 0.01)) * smoothstep(rel, 1.0, 0.85)
                        zz = 0.1 * g - 0.15 * rel * rel
                        if e > 0:
                            z = 0.1 + 0.25 * lay + 0.7 * 0.25 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_rel = rel
    return best, me, ve, q_rel
net  = worley(scale=34, bend=0.4, seed=2495)
mesh = (0.09 - net.border).smoothstep(0, 0.07)
f    = foliage()
r, s = tile_random(f.id, seed=2501).value, tile_random(f.id, seed=2502).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=2503)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=2504)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(mix("#d8788c", "#efe4e0", (white * 1.3 - 0.4 + 0.5 * r).clamp()), "#c94a64", mesh * 0.5), mix("#3a6a2c", "#5d8a3c", s), (f.rel + 0.22 * mesh - 0.1 * net.border).smoothstep(0.76, 0.86))
col  = mix(col, "#a81e38", f.vein * 0.85) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.8)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.5 + 0.1 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.045 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
