# Thorny devil lizard, 6 cm across: big conical thorns ringed by small ones, rust and cream blotches with dark borders
spikes = 0.7       # height of the thorns
@pixel(units=8, out="cone id base rib")
def thorns(x, y):
    best, me, bs, rb = 0, 0, 0, 0
    for g in range(9):
        i, j = floor(x) + g % 3 - 1, floor(y) + floor(g / 3) - 1
        u, v = i % 8, j % 8
        dx, dy = x - i - 0.5 * (j % 2) - 0.25 - 0.3 * (rnd(u, v, 1681) - 0.5), y - j - 0.5 - 0.3 * (rnd(u, v, 1682) - 0.5)
        r = 0.36 + 0.26 * rnd(u, v, 1683)
        d = hypot(dx, dy - 0.1 * (1 - hypot(dx, dy) / r)) / r
        th = atan2(dy, dx)
        if d < 1:
            z = (1 - d) ** 1.35 * (0.6 + r)
            if z > best:
                best, me, bs, rb = z, 1 + u + 8 * v, d, 0.5 + 0.5 * cos(11 * th + 6 * rnd(u, v, 1684))
    return best, me, bs, rb
t    = thorns()
r    = tile_random(t.id, seed=1691).value
peb  = worley(scale=40, bend=0.3, seed=1692)
dome = (1 - 1.7 * peb.f1).clamp()
z    = fbm(freq=3, octaves=3, gain=0.45, seed=1693)
fine = fbm(freq=80, octaves=5, gain=0.8, seed=1694)
col  = mix(mix("#d9b377", "#efdcae", fine), mix("#8f3f1c", "#c4682f", fine), (z - 0.5).smoothstep(0, 0.02))
col  = mix(col, "#3b241a", (0.03 - abs(z - 0.505)).smoothstep(0, 0.012) * 0.85)
col  = mix(col * (0.72 + 0.3 * dome + 0.12 * t.rib), "#f0e2bd", t.cone.smoothstep(0.35, 0.85) * 0.6)
material(relief=0.12, tile_size=0.06, base=surface(albedo=col, roughness=0.72 + 0.1 * fine, height=0.14 * dome + (0.35 + 0.75 * spikes) * t.cone + 0.03 * t.rib * t.cone.smoothstep(0, 0.1) + 0.03 * fine))
