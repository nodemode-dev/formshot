# 1950s kitchen wallpaper, fruit, 60 cm across: cherries, lemons, pears and apples in checked frames of mint, butter and white
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def leaf(px, py, a, l, w):                   # pointed leaf from 0, 0 along angle a: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    return 4 * w * u * (1 - u) - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@helper
def oval(px, py, a, l, w):                   # ellipse round 0, 0, half length l, half width w
    u, v = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
    return (1 - hypot(u / l, v / w)) * min(l, w)
@helper
def bend(d, slope):                          # distance to a curve from its height and its slope
    return abs(d) / sqrt(1 + slope * slope)
@pixel(units=4, out="color")
def drawn(x, y):
    i, j = floor(x), floor(y)
    n = (i + 2 * j) % 4
    px, py = x - i - 0.5, y - j - 0.5
    c = "#efe9d8"
    if n == 1 or n == 3:
        c = "#bcd3c2"
    c = mix(c, "#f0e2a4", 0.8 * (n == 2))
    e = 0.5 - max(abs(px), abs(py))
    c = mix(c, "#d9574a", ink((0.035 - e) * step(0.5, (floor(x * 12) + floor(y * 12)) % 2)))
    c = mix(c, "#7d8f86", ink(0.004 - abs(e - 0.04)))
    if n == 0:
        for S in (-1, 1):
            c = mix(c, "#4f6a3c", ink(min(0.009 - bend(px - S * 0.12 * (1 - (0.24 - py) / 0.5) ** 1.5 * 1.0, 0.3), min(py + 0.27, 0.1 - py))))
            c = mix(c, "#8f2028", ink(0.115 - hypot(px - S * 0.13, py - 0.14)))
            c = mix(c, "#cf3a3a", ink(0.1 - hypot(px - S * 0.13, py - 0.135)))
            c = mix(c, "#f2c9b8", ink(oval(px - S * 0.13 + 0.035, py - 0.1, -0.7, 0.03, 0.013)))
        d, v = leaf(px, py + 0.27, 0.35, 0.27, 0.055)
        c = mix(c, "#6d9150", ink(d))
        c = mix(c, "#42603a", ink(min(d, 0.005 - abs(v))))
    if n == 1:
        d = max(oval(px, py, -0.6, 0.23, 0.165), 0.05 - hypot(px - 0.19, py + 0.13))
        c = mix(c, "#a87f22", ink(d + 0.012))
        c = mix(c, "#ecc944", ink(d))
        c = mix(c, "#f5e79a", ink(oval(px + 0.05, py + 0.05, -0.6, 0.09, 0.035)))
        c = mix(c, "#b8912c", 0.6 * ink(min(d - 0.03, 0.006 - hypot(near(px, 0.05), near(py, 0.05)))))
        d, v = leaf(px + 0.17, py - 0.12, 2.9, 0.2, 0.05)
        c = mix(c, "#6d9150", ink(d))
        c = mix(c, "#42603a", ink(min(d, 0.005 - abs(v))))
    if n == 2:
        d = max(0.17 - hypot(px, py - 0.1), min(0.17 - 0.55 * (0.1 - py) - abs(px) + 0.06 * (py + 0.2), min(py + 0.2, 0.1 - py)))
        d = max(d, 0.085 - hypot(px, py + 0.13))
        c = mix(c, "#5f6f2a", ink(d + 0.012))
        c = mix(c, "#a9b84c", ink(d))
        c = mix(c, "#dfe09a", ink(oval(px + 0.06, py - 0.07, 1.4, 0.07, 0.025)))
        c = mix(c, "#5a4028", ink(min(0.01 - abs(px - 0.03 * (py + 0.2) * -9 * 0.3), min(py + 0.31, -0.2 - py))))
    if n == 3:
        d = max(0.15 - hypot(px - 0.065, py - 0.03), 0.15 - hypot(px + 0.065, py - 0.03))
        d = max(d, oval(px, py - 0.07, 0, 0.15, 0.13))
        c = mix(c, "#7d2a22", ink(d + 0.012))
        c = mix(c, "#cf4f3a", ink(d))
        c = mix(c, "#f0c8a4", ink(oval(px + 0.09, py + 0.03, -0.9, 0.05, 0.02)))
        c = mix(c, "#5a4028", ink(min(0.01 - abs(px - 0.02), min(py + 0.26, -0.08 - py))))
        d, v = leaf(px - 0.02, py + 0.17, -0.4, 0.18, 0.04)
        c = mix(c, "#6d9150", ink(d))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=673)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=674)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=675), amount=0.04, freq=4, seed=676)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=677).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0027, tile_size=0.6, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.55 + 0.1 * felt - 0.14 * hand - 0.05).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
