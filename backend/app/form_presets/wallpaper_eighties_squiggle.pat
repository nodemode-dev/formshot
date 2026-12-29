# 1980s squiggle print, 40 cm across: short zigzag worms in pink, yellow and turquoise at all angles on black
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=6, out="color")
def drawn(x, y):
    c = "#2a2a30"
    c = mix(c, "#e9e6dd", ink(0.035 - hypot(near(x * 1, 0.5), near(y + 0.25 * (round(x * 2) % 2), 0.5))))
    for J in range(2):
        for I in range(2):
            i, j = round(x) - I, round(y) - J
            kx, ky = i % 6, j % 6
            a = 6.2832 * rnd(kx, ky, 61)
            px, py = x - i - 0.5 - 0.3 * (rnd(kx, ky, 62) - 0.5), y - j - 0.5 - 0.3 * (rnd(kx, ky, 63) - 0.5)
            u, v = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
            z = abs(near(u, 0.24)) * 1.3 - 0.078
            d = min(0.055 - abs(v - z) * 0.61, 0.4 - abs(u))
            t = floor(3.99 * rnd(kx, ky, 64))
            K = "#e8709a"
            if t == 1:
                K = "#f0ce4c"
            if t == 2:
                K = "#46b8b4"
            if t == 3:
                K = "#8f7bd0"
            c = mix(c, "#2a2a30", ink(d + 0.03))
            c = mix(c, K, ink(d))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=451)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=452)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=453), amount=0.04, freq=4, seed=454)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=455).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0022, tile_size=0.4, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.55 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
