# Ivy stripe wallpaper, 70 cm across: ivy climbing on wavy stems in stripes between ruled lines, lobed leaves with pale veins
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
def bend(d, slope):                          # distance to a curve from its height and its slope
    return abs(d) / sqrt(1 + slope * slope)
ivy = [
    (-0.13, 0.04, -1, 0.182, 0.035, "#64854f"), (0.21, 0.207, 1, 0.216, -0.021, "#3f5f43"), (0.009, 0.373, -1, 0.173, -0.389, "#64854f"),
    (0.29, 0.54, 1, 0.183, -0.213, "#3f5f43"), (0.009, 0.707, -1, 0.194, 0.269, "#64854f"), (0.21, 0.873, 1, 0.19, 0.289, "#4f6f45"),
    (-0.13, 1.04, -1, 0.202, 0.294, "#3f5f43"), (0.05, 1.207, 1, 0.189, -0.388, "#4f6f45"), (-0.269, 1.373, -1, 0.178, 0.366, "#4f6f45"),
    (-0.03, 1.54, 1, 0.185, -0.375, "#64854f"), (-0.269, 1.707, -1, 0.194, 0.175, "#64854f"), (0.05, 1.873, 1, 0.206, 0.337, "#64854f")]
@pixel(units=4, out="color")
def drawn(x, y):
    q = round(x)
    px = x - q
    Y = y + 0.5 * (q % 2)
    c = "#ece5cd"
    c = mix(c, "#dfe3c8", ink(abs(px) - 0.42))
    c = mix(c, "#8c9c6a", ink(0.008 - abs(abs(px) - 0.42)))
    c = mix(c, "#b9c295", ink(0.005 - abs(abs(px) - 0.45)))
    c = mix(c, "#6b5a3e", ink(0.014 - bend(px - 0.16 * sin(3.14159 * Y), 0.5 * cos(3.14159 * Y))))
    for X, V, S, R, T, K in ivy:
        lx, ly = px - X, near(Y - V, 2)
        c = mix(c, "#6b5a3e", ink(0.009 - 0.7 * abs(ly + 0.3 * lx * S) - 0.5 * max(0, lx * S) - 0.5 * max(0, -lx * S - 0.16)))
        a = 1.5708 - S * (1.0 + T)
        b, m = -1, 9
        for o, k in ((0, 1), (1.05, 0.78), (-1.05, 0.78), (2.1, 0.5), (-2.1, 0.5)):
            d, v = leaf(lx, ly, a + o, R * k, 0.3 * R * k)
            b = max(b, d)
            if d > -0.01:
                m = min(m, abs(v))
        b = max(b, 0.28 * R - hypot(lx, ly))
        c = mix(c, "#2f4a33", ink(b + 0.012))
        c = mix(c, K, ink(b))
        c = mix(c, "#c9d3a4", ink(min(b, 0.0045 - m)))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=244)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=245)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=246), amount=0.04, freq=4, seed=247)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=248).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0029, tile_size=0.7, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
