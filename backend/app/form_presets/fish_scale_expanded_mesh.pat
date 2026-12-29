# Fish-scale expanded mesh, 35 cm across: architectural mesh, broad twisted strands curling like scales over half-round openings, champagne anodised
lift = 0.6         # tilt of the scales
@pixel(units=6, out="height solid id u")
def form(x, y):
    best, so, me, uu = 0, 0, 0, 0
    v = y * 2
    for k in range(3):
        j = floor(v) + k - 1
        o = 0.5 * (abs(j) % 2)
        i = floor(x - o)
        a = x - o - i - 0.5
        arc = 0.62 * cos(3.1416 * a) 
        t = v - j + 0.6 - arc
        w = 0.62 - 0.3 * abs(a)
        if t > 0 and t < w:
            z = 0.25 + lift * (t / w) * 0.75
            if z > best:
                best, so, me, uu = z, 1, 1 + i % 6 + 6 * ((j + 12) % 12), t / w
    return best, so, me, uu
m    = form()
r    = tile_random(m.id, seed=681).value
a    = aniso_noise(scale=(220, 8), octaves=3, gain=0.8, seed=688)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=695)
edge = m.u.smoothstep(0.86, 0.98)
material(relief=0.06, tile_size=0.35, base=surface(albedo=mix("#c0ab8a", "#ecdcc0", (0.35 * a + 0.25 * r + 0.2 * soft + 0.4 * edge).clamp()), metallic=m.solid.threshold(0.5), roughness=0.24 + 0.12 * a + 0.1 * soft, height=m.height, opacity=m.solid))
