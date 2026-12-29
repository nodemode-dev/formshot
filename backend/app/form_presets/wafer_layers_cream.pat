# Cream wafers, cut side, 9 cm across: thin crisp wafer sheets with hazelnut and vanilla cream between, stacked bars seen from the side
crumbs = 0.4       # crumbs on the cut
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t s")
def bars(x, y):
    q = 173
    ys = y * 4
    j = floor(ys)
    xs = x * 2 - 0.5 * (j % 2)
    i = floor(xs)
    u, v = i % 2, j % 4
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t, s = 0, 0
    ln = b + 0.5 + 0.004 * noise(x, y, 0.12, 0.05, q) + 0.01 * (rnd(u, v, q + 3) - 0.5)
    e = min(0.485 - abs(a + 0.01 * (rnd(u, v, q + 1) - 0.5)), 0.47 - abs(b)) + 0.006 * noise(x, y, 0.015, 0.015, q + 3)
    if e > 0:
        l = (ln - 0.03) / 0.94 * 4.5
        f = l - floor(l)
        s = floor(l)
        wf = smoothstep(f, 0.52, 0.47) * smoothstep(f, 0.0, 0.04)
        cell = 0.5 + 0.5 * cos(a * 150 + s * 2)
        t = wf
        h = 0.55 + 0.1 * rnd(u, v, q + 4) + 0.25 * wf - 0.14 * wf * cell * smoothstep(abs(f - 0.25), 0.2, 0.1) + 0.05 * smoothstep(e, 0, 0.02)
    return h, (1 + u + 2 * v) * (h > 0), a, b, t, s
p    = bars()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=183)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=193)
crumb = worley(scale=110, bend=0.6, seed=203).border.smoothstep(0, 0.3)
dirt = scatter(count=int(700 * crumbs + 10), shape="chip", size=0.005, scale=(0.2, 1), seed=213)
wafer = mix("#c98f4e", "#efcf97", 0.5 * crumb + 0.3 * fine + 0.2 * soft)
cream = mix(mix("#7b4a28", "#9a6238", soft), mix("#ead7ae", "#f0e6cc", soft), tile_random(p.id, seed=223).value.threshold(0.5))
on   = p.height.smoothstep(0.05, 0.3)
material(relief=0.012, tile_size=0.09, base=surface(albedo=(mix("#4d331d", mix(mix(cream, wafer, p.t), "#d7a868", dirt.height.smoothstep(0.2, 0.5) * 0.8), on)) * (1 - 0.4 * vary * tile_random(p.id, seed=233).value),
    roughness=0.5 + 0.35 * p.t, height=(p.height + 0.1 * crumb * p.t + 0.06 * dirt.height + 0.02 * fine) * (0.4 + 1.2 * depth)))
