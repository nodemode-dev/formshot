# Graph paper with pencil curves, 18 cm across: fine squares in pale orange with heavier lines each fifth and tenth, two pencil curves with marked points
folds = 0.12   # how far the folds stand up
aged = 0.15   # yellowed
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def bend(d, slope):                          # distance to a curve from its height and its slope
    return abs(d) / sqrt(1 + slope * slope)
@pixel(units=1, out="color")
def drawn(x, y):
    x, y = (x + 0.013) % 1, (y + 0.012) % 1
    c = "#ecebe4"
    m = min(abs(near(x, 0.02)), abs(near(y, 0.02)))
    c = mix(c, "#e39a6a", 0.55 * ink(0.0005 - m))
    m = min(abs(near(x, 0.1)), abs(near(y, 0.1)))
    c = mix(c, "#dd8450", 0.8 * ink(0.0009 - m))
    m = min(abs(near(x, 0.5)), abs(near(y, 0.5)))
    c = mix(c, "#cf6f3c", ink(0.0015 - m))
    g = 0.62 + 0.35 * noise(x, y, 0.004, 0.004, 961)
    a = y - 0.5 + 0.3 * sin(6.28318 * x)
    c = mix(c, "#4a4c52", g * ink(0.0024 - bend(a, 1.885 * cos(6.28318 * x))))
    b = near(y - 0.45 - 0.14 * sin(12.566 * x + 1) - 0.06 * sin(18.85 * x), 1)
    c = mix(c, "#55575e", g * ink(0.0016 - bend(b, 1.76 * cos(12.566 * x + 1) + 1.13 * cos(18.85 * x))) * step(0.35, fract(x * 40)))
    for K in range(3):
        X = (floor(x * 10) + K) / 10
        px, py = x - X, y - 0.5 + 0.3 * sin(6.28318 * X)
        c = mix(c, "#3f4147", g * ink(0.002 - min(abs(px - py), abs(px + py)) * 0.7 - 9 * step(0.012, max(abs(px), abs(py)))))
    return c
p    = drawn()
lay  = folded(count=(1, 1), fold=0.5, rumple=0.25, crumple=0.15, stiff=0.9, uneven=0.3, seed=777)
fib  = fbm(freq=110, octaves=5, gain=0.95, seed=778)
pulp = fbm(freq=26, octaves=6, gain=0.72, seed=779)
stn  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=780), amount=0.05, freq=4, seed=781)
tint = mix(p.color.blur(0.0005), p.color * "#e0c994" + "#0a0804", (aged * (0.3 + 0.9 * stn)).clamp()) * (1 - 0.12 * lay.crease)
material(relief=0.0017, tile_size=0.18, base=surface(albedo=tint * (0.88 + 0.12 * fib + 0.1 * pulp), roughness=(0.8 + 0.12 * pulp - 0.05 * fib + 0.1 * lay.crease).clamp(0.12, 1), height=folds * lay.height + 0.06 * fib + 0.05 * pulp))
