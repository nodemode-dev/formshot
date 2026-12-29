# Painted brush stroke wallpaper, 1 m across: broad strokes of indigo pulled down the wall side by side until the bristles run dry
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=8, out="color")
def drawn(x, y):
    c = "#e6e4dc"
    for k in range(3):
        q = floor(x + 0.33 * k)
        i = q % 8
        s = 4 * rnd(i, k, 201)
        l = 5.2 + 2 * rnd(i, k, 202)
        f = x + 0.33 * k - q - 0.5 + 0.05 * noise(x, y, 3, 3, 203 + k)
        t = near(y - s - l / 2, 8) + l / 2
        b = noise(x * 1.0, y, 0.045, 5, 210 + k) + 0.5 * noise(x, y, 0.02, 2.5, 220 + k)
        a = (t / l) * 1.25 + 0.9 * b - 0.45
        e = min(0.36 + 0.05 * b - abs(f), min(t + 0.12 * b, l - t))
        m = mix("#2b4468", "#8aa3b8", smoothstep(t / l + 0.4 * b, 0.0, 1.0))
        c = mix(c, m, smoothstep(e, -0.01, 0.03) * smoothstep(a, 0.75, 0.45) * (0.72 + 0.2 * smoothstep(b, -0.3, 0.3)))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=654)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=655)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=656), amount=0.04, freq=4, seed=657)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=658).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0035, tile_size=1, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.75 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=0.15 * (1 - grayscale(p.color)) + tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
