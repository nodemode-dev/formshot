# Crown glass roundels in lead, 50 cm across: round panes with spun rings and a broken knot in the middle, small coloured corners, dull lead strips
rings_ = 0.5       # depth of the spun rings
depth = 0.5        # depth of the relief
@pixel(units=1, out="height id a b t s")
def panes(x, y):
    q = 809
    ys = y * 3
    j = floor(ys)
    xs = x * 3
    i = floor(xs)
    u, v = i % 3, j % 3
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t, s = 0, 0
    d, an = hypot(a, b), atan2(b, a)
    r = d + 0.01 * sin(an * 2 + 6 * rnd(u, v, q + 1))
    ld = 0.017
    e = abs(d - 0.468)
    c = min(0.5 - abs(a), 0.5 - abs(b))
    side = min(e, c if d > 0.468 else 9)
    t = smoothstep(side, ld + 0.004, ld - 0.004)
    s = 1 if d < 0.468 else 2
    rg = 0.5 + 0.5 * sin(r * 95 + 6 * rnd(u, v, q + 2)) * (0.4 + 0.6 * rnd(floor(r * 15), u + 3 * v, q))
    h = 0.4 + 0.1 * rg * smoothstep(d, 0.05, 0.1) + 0.3 * smoothstep(d, 0.12, 0.0) + 0.05 * sin(d * 40)
    if s > 1.5:
        h = 0.42
    h = mix(h, 0.72 - 0.15 * (side / ld) ** 2, t)
    return h, (1 + u + 3 * v) * (h > 0), a, b, t, s
p    = panes()
r    = tile_random(p.id, seed=820).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=827)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=836)
bub  = scatter(count=300, size=0.0035, scale=(0.2, 1), softness=1, seed=844)
pane = mix(mix("#8fb08c", "#d6e2b4", 0.4 * soft + 0.6 * p.height), "#c9c06a", r * 0.45)
corn = mix("#a3282c", "#c9502f", soft)
gls  = mix(pane, corn, p.s.smoothstep(1.4, 1.6))
lead = mix("#5a5f62", "#8b9092", 0.5 * soft + 0.5 * fine)
material(relief=0.016, tile_size=0.5, base=surface(albedo=mix(gls, lead, p.t),
    roughness=mix(0.05 + 0.05 * soft, 0.6, p.t), height=(p.height * (0.8 + 0.4 * rings_) + 0.03 * bub.height * (1 - p.t) + 0.01 * fine * p.t) * (0.4 + 1.2 * depth)))
