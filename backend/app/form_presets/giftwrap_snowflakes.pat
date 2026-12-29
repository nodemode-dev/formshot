# Snowflake gift wrap, 40 cm across: branched silver foil snowflakes of three kinds on glossy winter red, tiny dots like falling snow
folds = 0.3   # how far the folds stand up
aged = 0.04   # yellowed
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=2, out="color gold")
def drawn(x, y):
    c, g = "#a3232f", 0
    for X, Y, R, K in ((0.5, 0.45, 0.42, 0), (1.48, 0.4, 0.3, 1), (0.45, 1.42, 0.31, 2), (1.42, 1.38, 0.43, 1), (1.0, 0.95, 0.16, 2), (0.0, 0.98, 0.17, 0), (1.0, 1.9, 0.16, 1), (1.98, 1.85, 0.17, 2)):
        px, py = near(x - X, 2) / R, near(y - Y, 2) / R
        r = hypot(px, py)
        if r < 1.1:
            a = abs(near(atan2(py, px) + 0.3 * X, 1.047198))
            u, v = r * cos(a), r * sin(a)
            d = min(0.032 - v, 1 - u)
            for B, L in ((0.3 + 0.08 * K, 0.3), (0.55, 0.32 - 0.07 * K), (0.78, 0.17)):
                s = (u - B) * 0.5 + v * 0.866
                d = max(d, min(0.026 - abs(v * 0.5 - (u - B) * 0.866), min(s, L - s)))
            if K == 0:
                d = max(d, 0.03 - abs(u - 0.22))
            if K == 1:
                d = max(d, 0.08 - abs(u - 0.98) - v)
            if K == 2:
                d = max(d, max(0.12 - r, 0.025 - abs(r - 0.2)))
            g = max(g, ink(d * R))
    i, j = floor(x * 9), floor(y * 9)
    g = max(g, ink((0.09 * rnd(i, j, 881) - hypot(x * 9 - i - 0.2 - 0.6 * rnd(i, j, 882), y * 9 - j - 0.2 - 0.6 * rnd(i, j, 883))) / 9) * step(0.45, rnd(i, j, 884)))
    return c, smoothstep(g, 0.35, 0.65)
p    = drawn()
lay  = folded(count=(2, 1), fold=0.5, rumple=0.25, crumple=0.15, stiff=0.8, uneven=0.3, seed=328)
fib  = fbm(freq=110, octaves=5, gain=0.95, seed=329)
pulp = fbm(freq=26, octaves=6, gain=0.72, seed=330)
stn  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=331), amount=0.05, freq=4, seed=332)
tint = mix(p.color.blur(0.0005), p.color * "#e0c994" + "#0a0804", (aged * (0.3 + 0.9 * stn)).clamp()) * (1 - 0.12 * lay.crease)
foil_ = "#d6dade" * (0.84 + 0.24 * pulp)
material(relief=0.0076, tile_size=0.4, base=surface(albedo=mix(tint * (0.88 + 0.12 * fib + 0.1 * pulp), foil_, p.gold), roughness=mix((0.34 + 0.12 * pulp - 0.05 * fib + 0.1 * lay.crease).clamp(0.12, 1), 0.26 + 0.2 * pulp, p.gold), height=folds * lay.height + 0.03 * fib + 0.025 * pulp, metallic=p.gold))
