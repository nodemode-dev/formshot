# Vacuum-formed sweet tray, 24 cm across: thin gold plastic sheet sucked into fluted cups and hearts, sharp highlights, stretched thin
dents = 0.3        # dents in the thin sheet
depth = 0.5        # depth of the relief
@pixel(units=1, out="height id a b t")
def cups(x, y):
    q = 769
    ys = y * 5
    j = floor(ys)
    xs = x * 5
    i = floor(xs)
    u, v = i % 5, j % 5
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    an, d = atan2(b, a), hypot(a, b)
    kind = rnd(u, v, q + 1)
    if kind < 0.45:
        e = 0.4 + 0.022 * cos(an * 18) - d
    elif kind < 0.75:
        e = 0.4 - max(abs(a), abs(b)) - 0.12 * max(0, abs(a) + abs(b) - 0.58)
        e = min(e, 0.55 - 0.7071 * (abs(a) + abs(b)))
    else:
        ax = abs(a)
        e = min(0.44 - max(ax * 0.72 + b * 0.72 + 0.03, 0) * 1.25, 0.24 - hypot(ax - 0.19, b + 0.11)) if b < 0.0 else 0.29 - (ax * 0.76 + b * 0.72)
    w = clamp(e / 0.13, 0, 1)
    t = w
    h = 0.85 - 0.72 * (w * w * (3 - 2 * w)) + 0.07 * smoothstep(abs(e + 0.025), 0.03, 0) + 0.1 * smoothstep(d, 0.14, 0.0) * w
    return h, (1 + u + 5 * v) * (h > 0), a, b, t
p    = cups()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=780)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=787)
den  = scatter(count=int(90 * dents + 3), size=0.022, scale=(0.3, 1), softness=1, outline="natural", seed=796)
pull = fbm(freq=22, octaves=3, gain=0.5, seed=804)
material(relief=0.075, tile_size=0.24, base=surface(albedo=mix("#a87830", "#e9c777", 0.45 * p.height + 0.35 * soft + 0.2 * pull),
    roughness=0.16 + 0.12 * pull + 0.06 * fine, height=(p.height + 0.03 * pull - 0.05 * den.height) * (0.4 + 1.2 * depth), metallic=0.0))
