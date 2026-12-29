# Macarons, 24 cm across: smooth almond shells in pastel pink, pistachio, lemon and lilac standing in rows with frilled feet
crack = 0.3        # hairline cracks in the shells
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t")
def shells(x, y):
    q = 244
    ys = y * 5
    j = floor(ys)
    xs = x * 5
    i = floor(xs)
    u, v = i % 5, j % 5
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    d = hypot(a + 0.03 * (rnd(u, v, q + 1) - 0.5), b + 0.03 * (rnd(u, v, q + 2) - 0.5))
    w = 0.42 + 0.02 * rnd(u, v, q + 3)
    an = atan2(b, a)
    ft = 0.022 * (0.5 + 0.5 * sin(an * 23 + 7 * rnd(u, v, q + 4)) * sin(an * 37)) + 0.01
    if d < w + 0.045:
        t = smoothstep(d, w, w - 0.012)
        h = 0.32 + 0.5 * sqrt(max(1 - (d / w) ** 2.4, 0)) if d < w else 0.3 * smoothstep(d, w + 0.02 + ft, w + ft - 0.005)
    return h, (1 + u + 5 * v) * (h > 0), a, b, t
p    = shells()
hue  = ramp(tile_random(p.id, seed=255).value, [(0, "#eaa9b4"), (0.22, "#b9cc93"), (0.44, "#f0dc95"), (0.62, "#c3addb"), (0.8, "#e3bb93"), (0.92, "#8a5a48")], interpolation="constant")
soft = fbm(freq=6, octaves=6, gain=0.62, seed=262)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=271)
net  = fractures(mode="network", scale=9, width=0.0012, wiggle=0.6, branches=0.4, seed=279).depth * (soft - 0.5).smoothstep(0, 0.1)
crumb = fbm(freq=60, octaves=4, gain=0.8, seed=290)
on   = p.height.smoothstep(0.02, 0.15)
slate = mix("#e6e0d8", "#efebe4", soft)
material(relief=0.045, tile_size=0.24, base=surface(albedo=(mix(slate * (1 - 0.35 * on.blur(0.012)), mix(hue * (0.7 + 0.5 * crumb), hue * (0.92 + 0.1 * soft) * (1 - 0.25 * crack * net), p.t), on)) * (1 - 0.4 * vary * tile_random(p.id, seed=297).value),
    roughness=mix(0.8, 0.36 + 0.1 * fine, p.t), height=(p.height + 0.03 * crumb * (1 - p.t) * on - 0.02 * crack * net + 0.006 * fine) * (0.4 + 1.2 * depth)))
