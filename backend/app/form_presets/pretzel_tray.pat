# Soft pretzels, 48 cm across: knotted lye pretzels in rows, shiny chestnut skin, split pale bellies, coarse salt
salt = 0.6         # coarse salt
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@helper
def ell(px, py, cx, cy, w, h_, rr):
    d = hypot((px - cx) / w, (py - cy) / h_)
    return abs(d - 1) * min(w, h_)
@pixel(units=1, out="height id a b t")
def knots(x, y):
    q = 729
    ys = y * 3
    j = floor(ys)
    xs = x * 3
    i = floor(xs)
    u, v = i % 3, j % 3
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    a, b = a + 0.03 * (rnd(u, v, q + 1) - 0.5), b + 0.03 * (rnd(u, v, q + 2) - 0.5)
    an = 0.3 * (rnd(u, v, q + 3) - 0.5)
    a, b = a * cos(an) + b * sin(an), b * cos(an) - a * sin(an)
    b = -b
    s = abs(a)
    wd = 0.085 - 0.03 * smoothstep(b, 0.0, 0.22)
    d1 = ell(s, b, 0.0, 0.0, 0.36, 0.33, 0)
    if b > 0.2:
        d1 = 9
    h1 = sqrt(max(1 - (d1 / wd) ** 2, 0))
    d2, t2 = line(s, b, 0.3, 0.17, 0.17, 0.27)
    d4, t4 = line(s, b, 0.17, 0.27, 0.02, 0.12)
    h2 = sqrt(max(1 - (min(d2, d4) / 0.06) ** 2, 0)) * 0.9
    d3, t3 = line(a, b, -0.03, 0.13, 0.17, -0.27)
    d5, t5 = line(a, b, 0.03, 0.13, -0.17, -0.27)
    d6 = hypot(a, b - 0.13)
    h3 = sqrt(max(1 - (d3 / 0.05) ** 2, 0)) * 0.95
    h5 = sqrt(max(1 - (d5 / 0.05) ** 2, 0)) * 0.85
    h6 = sqrt(max(1 - (d6 / 0.08) ** 2, 0))
    h = max(max(h1, h2), max(max(h3, h5), h6))
    t = smoothstep(b, -0.24, -0.27) * smoothstep(abs(d1), 0.045, 0.02) * smoothstep(s, 0.2, 0.14) * (h1 >= h)
    h = 0.85 * h + 0.05 * (h > 0)
    return h, (1 + u + 3 * v) * (h > 0), a, b, t
p    = knots()
r    = tile_random(p.id, seed=740).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=747)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=756)
on   = p.height.smoothstep(0.02, 0.12)
gr   = scatter(density=p.height.smoothstep(0.5, 0.8), count=int(1500 * salt + 20), size=0.0055, scale=(0.4, 1), shape="chip", seed=764)
st   = gr.height.smoothstep(0.2, 0.4)
crust = ramp(0.5 * soft + 0.25 * r + 0.3 * p.height, [(0.2, "#8c4417"), (0.5, "#a9571f"), (0.8, "#7c3a14"), (1, "#5c2a10")])
crust = mix(crust, "#eccf9a", p.t * (0.7 + 0.3 * fine))
paper = mix("#cbb491", "#dcc8a6", 0.6 * fine + 0.4 * soft)
material(relief=0.05, tile_size=0.48, base=surface(albedo=(mix(paper * (1 - 0.35 * on.blur(0.012)), mix(crust, "#f0eee8", st), on)) * (1 - 0.4 * vary * tile_random(p.id, seed=775).value),
    roughness=mix(0.8, 0.24 + 0.15 * fine + 0.4 * max(p.t, st), on), height=(p.height + 0.07 * gr.height + 0.01 * fine - 0.05 * p.t) * (0.4 + 1.2 * depth)))
