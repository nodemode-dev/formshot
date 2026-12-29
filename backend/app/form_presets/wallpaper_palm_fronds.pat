# Palm frond wallpaper, 90 cm across: feathered palm fronds lying over one another in deep and sea greens on warm white
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
fronds_ = [
    (0.107, 0.703, 4.095, 0.613, -0.046, 0), (0.256, 0.734, 4.135, 0.536, 0.037, 1), (0.397, 0.778, 0.744, 0.527, 0.08, 2), (0.358, 0.26, 5.051, 0.576, -0.07, 3),
    (0.551, 0.664, 1.036, 0.578, -0.075, 4), (0.337, 0.083, 1.284, 0.617, -0.019, 5), (0.99, 0.439, 3.815, 0.605, 0.037, 6), (0.112, 0.589, 3.98, 0.522, -0.081, 7),
    (0.875, 0.514, 1.217, 0.554, -0.056, 8)]
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#ebe6d6"
    for X, Y, A, L, B, K in fronds_:
        px, py = near(x - X, 1), near(y - Y, 1)
        u, v = px * cos(A) + py * sin(A), py * cos(A) - px * sin(A)
        u += L / 2
        v -= 4 * B * (u / L) * (u / L - 1)
        t = clamp(u / L, 0, 1)
        w = 0.17 * sqrt(max(4 * t * (1 - t), 0)) * (1 - 0.35 * t) + 0.002
        q = abs(v)
        s = near(u - 0.75 * q, 0.026)
        d = min((0.0115 * (1.05 - (q / w) ** 2) - abs(s)) * 0.8, w - q)
        d = min(d, min(u, L - u))
        sh = 0.3 + 0.7 * rnd(K, 1, 91)
        c = mix(c, "#c9cdb4", 0.5 * ink(min(w - abs(v - 0.012), min(u, L - u))) * ink(0.0125 - abs(near(u - 0.012 - 0.75 * abs(v - 0.012), 0.026))))
        e = mix(mix("#1f5145", "#6a9a6b", sh), "#a5bf86", 0.35 * step(0, s))
        c = mix(c, e, ink(d))
        c = mix(c, "#d5cf9a", ink(min(0.003 * (1.2 - t) - q, min(u + 0.05, L - u))))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=763)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=764)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=765), amount=0.04, freq=4, seed=766)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=767).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0033, tile_size=0.9, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.62 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
