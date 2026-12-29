# Contour map paper, 40 cm across: brown height lines close on the slopes and wide on the tops, thicker every fifth, green woods and a blue stream
folds = 0.6   # how far the folds stand up
aged = 0.3   # yellowed
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=1, out="color")
def drawn(x, y):
    h_ = fbm(x, y, 0.55, 0.55, 921, 5, 0.42)
    gx = fbm(x + 0.002, y, 0.55, 0.55, 921, 5, 0.42) - h_
    gy = fbm(x, y + 0.002, 0.55, 0.55, 921, 5, 0.42) - h_
    s = max(hypot(gx, gy) / 0.002, 0.15)
    c = mix("#e9e3cf", "#d9cfae", smoothstep(h_, 0.1, 0.55))
    w = fbm(x, y, 0.3, 0.3, 922, 5, 0.6)
    c = mix(c, "#c2d1a4", ink((w - 0.12) * 0.1))
    c = mix(c, "#8fa878", ink(min((w - 0.12) * 0.1, 0.0022 - hypot(near(x, 0.0125), near(y - 0.00625 * (round(x * 80) % 2), 0.0125)))) * 0.8)
    n = near(h_ * 40, 1) / 40 / s
    m = near(h_ * 8, 1) / 8 / s
    c = mix(c, "#a5714a", ink(0.0009 - abs(n)))
    c = mix(c, "#8a5534", ink(0.0019 - abs(m)))
    r = fbm(x, y, 0.5, 0.5, 923, 4, 0.45)
    rs = max(hypot(fbm(x + 0.002, y, 0.5, 0.5, 923, 4, 0.45) - r, fbm(x, y + 0.002, 0.5, 0.5, 923, 4, 0.45) - r) / 0.002, 0.2)
    c = mix(c, "#4f86a8", ink(0.0028 - abs(r - 0.05) / rs))
    c = mix(c, "#5b6f86", ink(0.0004 - min(abs(near(x - 0.125, 0.25)), abs(near(y - 0.125, 0.25)))))
    i, j = floor(x * 7), floor(y * 7)
    px, py = x * 7 - i - 0.5 + 0.5 * (rnd(i, j, 924) - 0.5), y * 7 - j - 0.5 + 0.5 * (rnd(i, j, 925) - 0.5)
    if rnd(i, j, 926) > 0.8:
        c = mix(c, "#33363a", ink(min(0.004 - abs((py * 1.0 - 0.02) / 7), 1) - 9 * step(0.03, abs(px))))
        c = mix(c, "#33363a", ink((0.07 - abs(px) - abs(py)) / 7))
    return c
p    = drawn()
lay  = folded(count=(3, 2), fold=0.5, rumple=0.25, crumple=0.15, stiff=0.9, uneven=0.3, seed=174)
fib  = fbm(freq=110, octaves=5, gain=0.95, seed=175)
pulp = fbm(freq=26, octaves=6, gain=0.72, seed=176)
stn  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=177), amount=0.05, freq=4, seed=178)
tint = mix(p.color.blur(0.0005), p.color * "#e0c994" + "#0a0804", (aged * (0.3 + 0.9 * stn)).clamp()) * (1 - 0.12 * lay.crease)
material(relief=0.0057, tile_size=0.4, base=surface(albedo=tint * (0.88 + 0.12 * fib + 0.1 * pulp), roughness=(0.76 + 0.12 * pulp - 0.05 * fib + 0.1 * lay.crease).clamp(0.12, 1), height=folds * lay.height + 0.03 * fib + 0.025 * pulp))
