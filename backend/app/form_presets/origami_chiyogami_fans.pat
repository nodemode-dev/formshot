# Origami paper, fans and plum blossom, 15 cm across: open folding fans, plum blossoms and gold mist on vermilion, screen-printed washi for folding
folds = 0.55   # how far the folds stand up
aged = 0.06   # yellowed
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@pixel(units=2, out="color gold")
def drawn(x, y):
    c, g = "#b5352c", 0
    m = fbm(x, y * 2, 0.9, 0.35, 901, 3, 0.4)
    g = ink((m - 0.12) * 0.1)
    for k in range(2):
        px, py = near(x - 0.5 - k, 2), near(y - 0.72 - k, 2)
        T = 0.25 - 0.5 * k
        r, a = hypot(px, py), atan2(px, -py) - T
        f = min(0.56 - r, (1.12 - abs(a)) * r)
        K, L = "#efe6d0", "#2f5f6b"
        if k == 1:
            K, L = "#e9c9b0", "#5a3f73"
        if f > -0.02:
            g = g * (1 - ink(f + 0.012))
            c = mix(c, "#33292a", ink(f + 0.012))
            c = mix(c, K, ink(min(f, r - 0.22)))
            c = mix(c, L, ink(min(min(f, r - 0.3 - 0.05 * sin(5 * a + k)), 0.5 - r)))
            c = mix(c, "#c98f4a", ink(min(f, 0.22 - r)))
            c = mix(c, "#33292a", 0.5 * ink(min(f, 0.0025 - r * abs(near(a, 0.2036)))))
            for A in (-0.7, 0.05, 0.72):
                u, v = r * cos(a - A) - 0.42, r * sin(a - A)
                c = mix(c, "#efe6d0", ink(bloom(u, v, 0.07, 5, 0.3, A)))
                c = mix(c, "#c9414a", ink(0.018 - hypot(u, v)))
            g = max(g, ink(min(f, 0.006 - abs(r - 0.545))))
        px, py = near(x - 1.45 - k, 2), near(y - 0.45 - k, 2)
        for X, Y, R, K in ((0, 0, 0.19, "#efe0d0"), (0.25, 0.2, 0.12, "#e69a98"), (-0.2, 0.26, 0.09, "#efe0d0"), (0.16, -0.24, 0.08, "#e69a98")):
            d = -9
            for Z in range(5):
                A = 1.2566 * Z + 3 * X
                d = max(d, 0.42 * R - hypot(px - X - 0.52 * R * cos(A), py - Y - 0.52 * R * sin(A)))
            s = hypot(px - X, py - Y)
            g = g * (1 - ink(d))
            c = mix(c, K, ink(d))
            c = mix(c, "#a32c30", ink(min(0.0035 - 0.5 * s * abs(near(atan2(py - Y, px - X) - 3 * X, 0.62832)), min(0.45 * R - s, d))))
            g = max(g, ink(0.13 * R - s))
    return c, smoothstep(g, 0.35, 0.65)
p    = drawn()
lay  = folded(count=(2, 2), fold=0.5, rumple=0.25, crumple=0.15, stiff=0.9, uneven=0.3, seed=31)
fib  = fbm(freq=110, octaves=5, gain=0.95, seed=32)
pulp = fbm(freq=26, octaves=6, gain=0.72, seed=33)
stn  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=34), amount=0.05, freq=4, seed=35)
tint = mix(p.color.blur(0.0005), p.color * "#e0c994" + "#0a0804", (aged * (0.3 + 0.9 * stn)).clamp()) * (1 - 0.12 * lay.crease)
foil_ = "#d9b566" * (0.84 + 0.24 * pulp)
material(relief=0.0027, tile_size=0.15, base=surface(albedo=mix(tint * (0.88 + 0.12 * fib + 0.1 * pulp), foil_, p.gold), roughness=mix((0.6 + 0.12 * pulp - 0.05 * fib + 0.1 * lay.crease).clamp(0.12, 1), 0.26 + 0.2 * pulp, p.gold), height=folds * lay.height + 0.06 * fib + 0.05 * pulp, metallic=p.gold))
