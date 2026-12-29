# Misty forest wallpaper, 2 m across: rows of fir trees fading into fog, layer behind layer in grey blue
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#c9d2d2"
    for K in range(-1, 6):
        n = K % 5
        b = 0.2 * K + 0.22
        N = 9 + 2 * (n % 3)
        q = floor(x * N + rnd(n, 1, 261))
        top = -1
        for I in range(-1, 2):
            i = (q + I) % N
            px = near(x * N + rnd(n, 1, 261) - q - I - 0.5 - 0.6 * (rnd(i, n, 262) - 0.5), N) / N
            l = 0.13 + 0.12 * rnd(i, n, 263)
            t = (y - b + l) / l
            saw = fract(t * (9 + 4 * rnd(i, n, 264)))
            w = (0.05 + 0.02 * rnd(i, n, 265)) * t * (0.55 + 0.55 * saw) * (1 + 0.5 * noise(x, y, 0.012, 0.006, 266))
            top = max(top, min(w + 0.0012 - abs(px), y - b + l))
        f = smoothstep(y - b, -0.17, 0.1)
        e = mix(mix("#33474d", "#6f858a", 0.5 + 0.5 * sin(1.2566 * n)), "#c9d2d2", f)
        top = max(top, y - b + 0.03 + 0.01 * noise(x, y, 0.1, 0.1, 267 + n))
        c = mix(c, e, ink(top) * step(y - b, 0.12))
        c = mix(c, "#c9d2d2", 0.92 * smoothstep(y - b, 0.0, 0.1) * step(y - b, 0.4))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=777)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=778)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=779), amount=0.04, freq=4, seed=780)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=781).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0049, tile_size=2, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
