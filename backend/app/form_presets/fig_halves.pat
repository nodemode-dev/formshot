# Figs cut in half, 24 cm across: purple skins, white pith and rosy flesh full of golden seeds, laid out in rows
ripe = 0.6         # how red the flesh is
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t s")
def figs(x, y):
    q = 281
    ys = y * 4
    j = floor(ys)
    xs = x * 4
    i = floor(xs)
    u, v = i % 4, j % 4
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t, s = 0, 0
    a, b = a + 0.04 * (rnd(u, v, q + 1) - 0.5), b + 0.04 * (rnd(u, v, q + 2) - 0.5)
    g = 0.8 * (rnd(u, v, q + 3) - 0.5)
    a, b = a * cos(g) + b * sin(g), b * cos(g) - a * sin(g)
    d = hypot(a / (0.4 + 0.24 * clamp(b, -0.3, 0.2)), (b + 0.02) / 0.46)
    if d < 1:
        t = d + 0.05 * noise(x, y, 0.03, 0.03, q)
        s = atan2(b - 0.04, a)
        h = 0.5 + 0.1 * rnd(u, v, q + 5) + 0.16 * smoothstep(d, 1, 0.86) - 0.16 * smoothstep(d, 0.5, 0.05) + 0.3 * smoothstep(d, 0.86, 0.97) * 0
    return h, (1 + u + 4 * v) * (h > 0), a, b, t, s
p    = figs()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=289)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=300)
sd   = scatter(density=p.t.smoothstep(0.62, 0.5) * p.height.smoothstep(0.1, 0.2), count=5000, size=0.0052, scale=(0.6, 1), value=(0.6, 1), seed=307)
@pixel(units=1, out="ray")
def rays(x, y):
    return 0.5 + 0.35 * sin(p.s * 38 + 5 * noise(x, y, 0.03, 0.03, 316)) + 0.15 * sin(p.s * 90)
f    = rays()
on   = p.height.smoothstep(0.1, 0.3)
flesh = ramp(0.5 * f.ray + 0.5 * soft + 0.35 * (ripe - 0.6), [(0.15, "#7d1f33"), (0.5, "#b8434f"), (0.9, "#e2958a")])
pith = mix("#e6d3b4", "#f0e8d2", fine)
col  = mix(mix(flesh, "#e0b45c", sd.height.smoothstep(0.1, 0.4)), mix(pith, "#c98c86", f.ray * 0.35), p.t.smoothstep(0.62, 0.76))
col  = mix(col, mix("#3b2338", "#6a4460", fine), p.t.smoothstep(0.93, 0.97))
wood = mix("#8b6a4c", "#b08c66", aniso_noise(scale=(5, 160), octaves=4, gain=0.7, seed=324))
material(relief=0.05, tile_size=0.24, base=surface(albedo=(mix(wood, col, on)) * (1 - 0.4 * vary * tile_random(p.id, seed=335).value),
    roughness=mix(0.7, 0.22 + 0.2 * p.t, on), height=(p.height + (0.05 * sd.height + 0.03 * f.ray * p.t.smoothstep(0.9, 0.5)) * on) * (0.4 + 1.2 * depth)))
