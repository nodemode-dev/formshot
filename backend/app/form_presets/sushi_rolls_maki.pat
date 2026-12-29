# Maki sushi rolls, 11 cm across: rounds of rice in dark seaweed with salmon, cucumber and avocado hearts, set out on slate
wet  = 0.5         # moisture on the filling
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t")
def maki(x, y):
    q = 609
    ys = y * 3
    j = floor(ys)
    xs = x * 3
    i = floor(xs)
    u, v = i % 3, j % 3
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    a, b = a + 0.04 * (rnd(u, v, q + 1) - 0.5), b + 0.04 * (rnd(u, v, q + 2) - 0.5)
    d, an = hypot(a, b), atan2(b, a)
    w = 0.44 + 0.012 * sin(an * 3 + 6 * rnd(u, v, q + 3)) + 0.004 * noise(x, y, 0.01, 0.01, q)
    if d < w:
        g = 6.2832 * rnd(u, v, q + 4)
        a2, b2 = a * cos(g) + b * sin(g), b * cos(g) - a * sin(g)
        kind = floor(rnd(u, v, q + 5) * 3)
        f1 = -box(a2 + 0.09, b2, 0.085, 0.13, 0.03) + 0.006 * noise(x, y, 0.02, 0.02, q + 2)
        f2 = -box(a2 - 0.1, b2, 0.08, 0.12, 0.05) + 0.006 * noise(x, y, 0.02, 0.02, q + 4)
        h = 0.62 + 0.08 * rnd(u, v, q + 6)
        t = 1
        if w - d < 0.034:
            t = 0.5
            h += 0.02
        elif f1 > 0:
            t = 2 + kind
            h += 0.05 * smoothstep(f1, 0, 0.03)
        elif f2 > 0:
            t = 2 + (kind + 1) % 3
            h += 0.05 * smoothstep(f2, 0, 0.03)
    return h, (1 + u + 3 * v) * (h > 0), a, b, t
p    = maki()
g    = worley(scale=54, stretch=2, bend=0.3, seed=620)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=627)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=636)
gr   = (1 - g.f1 * g.f1).clamp() * g.border.smoothstep(0, 0.2)
rice = mix("#c9c0ac", "#f0ede4", gr * (0.7 + 0.3 * tile_random(g.id, seed=644).value))
fil  = p.t.smoothstep(1.4, 1.6)
fibre = warp(aniso_noise(scale=(20, 90), octaves=3, gain=0.6, seed=655), amount=0.03, seed=662)
fish = mix("#dd6236", "#f5a67c", fibre)
cuc  = mix("#a7c47a", "#dbe6b4", soft)
avo  = mix("#b9c25a", "#e2db8a", soft)
fcol = mix(mix(fish, cuc, (p.t - 2.5).smoothstep(0, 0.01)), avo, (p.t - 3.5).smoothstep(0, 0.01))
nori = mix("#1f2622", "#36423a", fine)
on   = p.t.smoothstep(0.1, 0.4)
slate = mix("#4f5357", "#6d7174", 0.6 * soft + 0.4 * fine)
col  = mix(mix(nori, rice, p.t.smoothstep(0.7, 0.9)), fcol, fil)
ri   = p.t.smoothstep(0.7, 0.9) * (1 - fil)
material(relief=0.028, tile_size=0.11, base=surface(albedo=(mix(slate, col, on)) * (1 - 0.4 * vary * tile_random(p.id, seed=671).value),
    roughness=mix(0.6, mix(0.42, 0.4 - 0.3 * wet, fil), on), height=(p.height + 0.1 * (gr - 0.5) * ri + 0.01 * fine) * (0.4 + 1.2 * depth)))
