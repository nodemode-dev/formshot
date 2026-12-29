# Scenic wallpaper, rolling hills, 1.4 m across: folk-art hills behind hills with ploughed fields, round trees and hedges, printed in six flat greens and golds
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
    c = "#a9b98a"
    for K in range(-2, 9):
        n = K % 8
        e = 0.125 * K + 0.045 * sin(6.28318 * (x * (1 + n % 2) + rnd(n, 1, 81))) + 0.018 * sin(6.28318 * (3 * x + rnd(n, 2, 81)))
        d = y - e
        s = floor(x * 9 + 9 * rnd(n, 4, 82))
        for I in range(2):
            q = (s + I) % 9
            tx = near(x * 9 + 9 * rnd(n, 4, 82) - s - I - 0.6 * (rnd(q, n, 83) - 0.5), 9) / 9
            tr = 0.017 + 0.016 * rnd(q, n, 84)
            if rnd(q, n, 85) > 0.3:
                c = mix(c, "#5a4632", ink(min(0.003 - abs(tx), min(d + 1.6 * tr, 0.004 - d))))
                c = mix(c, "#2f4f3a", ink(tr - hypot(tx, d + 2 * tr)))
                c = mix(c, "#5b7f52", ink(0.7 * tr - hypot(tx + 0.25 * tr, d + 2.25 * tr)))
        g = "#6f8f5a"
        if n % 4 == 1:
            g = "#c9ab58"
        if n % 4 == 2:
            g = "#4f7655"
        if n % 4 == 3:
            g = "#9caf62"
        c = mix(c, mix("#33503c", g, smoothstep(d, 0.002, 0.004)), ink(d))
        w = d
        if n % 2 == 1:
            w = d * 0.6 + 0.35 * near(x + rnd(n, 1, 81), 1)
        c = mix(c, "#f0e6bd", 0.45 * ink(min(0.0014 - abs(near(w, 0.014)), d - 0.006)))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=525)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=526)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=527), amount=0.04, freq=4, seed=528)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=529).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0041, tile_size=1.4, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
