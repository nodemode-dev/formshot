# Moulded pulp egg carton, 30 cm across: grey recycled paper pressed into cups and pointed posts, fuzzy fibres, flecks of old print
flecks = 0.4       # coloured flecks in the pulp
depth = 0.5        # depth of the relief
@pixel(units=1, out="height id a b t")
def cups(x, y):
    q = 257
    ys = y * 5
    j = floor(ys)
    xs = x * 5
    i = floor(xs)
    u, v = i % 5, j % 5
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    d = hypot(a, b)
    sq = (abs(a) ** 3 + abs(b) ** 3) ** 0.3333
    c = 0.5 - abs(a)
    e = 0.5 - abs(b)
    post = hypot(c, e)
    cup = smoothstep(sq, 0.2, 0.47)
    h = 0.1 + 0.42 * cup
    sadd = smoothstep(min(c, e), 0.1, 0.0)
    h = h + 0.42 * smoothstep(post, 0.24, 0.07) - 0.12 * smoothstep(post, 0.05, 0.02)
    an = atan2(b, a)
    t = smoothstep(sq, 0.22, 0.17)
    h += 0.05 * smoothstep(abs(fract(an * 1.27324 + 0.5) - 0.5), 0.12, 0.05) * smoothstep(sq, 0.2, 0.3) * smoothstep(sq, 0.42, 0.35)
    return h, (1 + u + 5 * v) * (h > 0), a, b, t
p    = cups()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=266)
pulp = warp(fbm(freq=40, octaves=5, gain=0.85, seed=274), amount=0.01, seed=285)
fib  = scratches(count=3800, length=(0.006, 0.022), width=0.0014, angle_spread=180, curve=0.7, seed=292)
fl   = scatter(count=int(1500 * flecks + 5), shape="chip", size=0.003, scale=(0.2, 1), aspect=0.4, profile="flat", seed=301)
fk   = ramp(tile_random(fl.id, seed=309).value, [(0, "#4c5a78"), (0.4, "#7b4640"), (0.7, "#e6e4dc")], interpolation="constant")
material(relief=0.16, tile_size=0.3, base=surface(albedo=mix(mix("#7f827f", "#b6b7b1", 0.45 * pulp + 0.35 * fib + 0.2 * soft) * (0.72 + 0.35 * p.height), fk, fl.height.smoothstep(0.2, 0.5) * 0.6),
    roughness=0.95, height=(p.height + 0.03 * pulp + 0.012 * fib) * (0.4 + 1.2 * depth)))
