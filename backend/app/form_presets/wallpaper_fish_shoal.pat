# Fish shoal wallpaper, 50 cm across: fat little fish with drawn scales swimming in rows, every second row the other way, ripples between
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=4, out="color")
def drawn(x, y):
    c = "#23424f"
    c = mix(c, "#3a6472", ink(0.012 - abs(near(y + 0.03 * sin(12.566 * x), 0.25))))
    j = floor(y)
    sd = 1 - 2 * (j % 2)
    X = x + 0.5 * (j % 2)
    i = floor(X)
    px, py = (X - i - 0.5) * sd, y - j - 0.5 + 0.04 * sin(6.28318 * X)
    b = 0.21 * (1 - (abs(px + 0.05) / 0.36) ** 2.2) - abs(py)
    tail = min(-0.75 * (0.24 + px) + 0.02 - abs(py), px + 0.45 + 0.18 * abs(py))
    tail = min(tail, -0.24 - px)
    d = max(b, tail)
    fin = min(0.13 - hypot(px + 0.02, (py + 0.15) * 1.2), -0.12 - py)
    c = mix(c, "#23424f", ink(max(d, fin) + 0.03))
    c = mix(c, "#d9824a", ink(fin))
    h = "#e9ddc0"
    if (i + j) % 3 == 1:
        h = "#d9a24a"
    c = mix(c, h, ink(d))
    c = mix(c, "#d9824a", ink(tail))
    r = 0.095
    m = round(px / r)
    n = near(py - 0.5 * r * (m % 2), r)
    sc = abs(hypot(px - m * r - 0.045, n) - 0.055)
    c = mix(c, "#2f5a69", ink(min(min(b - 0.02, 0.008 - sc), min(0.13 - px, px + 0.24)) ))
    c = mix(c, "#2f5a69", ink(min(b, 0.009 - abs(hypot(px - 0.42, py) - 0.27))))
    c = mix(c, "#2f5a69", ink(0.035 - hypot(px - 0.21, py + 0.04)))
    c = mix(c, "#f0ead8", ink(0.013 - hypot(px - 0.215, py + 0.048)))
    c = mix(c, "#2f5a69", ink(min(tail, 0.006 - abs(near(py, 0.06)))))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=83)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=84)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=85), amount=0.04, freq=4, seed=86)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=87).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0025, tile_size=0.5, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
