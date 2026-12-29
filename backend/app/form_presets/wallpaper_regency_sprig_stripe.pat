# Regency stripe wallpaper, 80 cm across: broad sage and cream stripes with pin lines, a rose sprig climbing every other stripe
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
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@helper
def bend(d, slope):                          # distance to a curve from its height and its slope
    return abs(d) / sqrt(1 + slope * slope)
sprig = [
    (0, 0.5, -1.9, 0.42, 0.05, "#6f8a5e"), (0, 0.28, -0.7, 0.3, 0.045, "#7f9a69"), (-0.03, 0.1, -2.5, 0.28, 0.045, "#6f8a5e"), (0, -0.05, -0.8, 0.22, 0.035, "#7f9a69")]
@pixel(units=8, out="color ink_")
def drawn(x, y):
    c = "#eae2cb"
    b = 0.5 - abs(near(x - 1, 2))
    c = mix(c, "#a9bda2", ink(b))
    c = mix(c, "#c2d1b8", ink(b) * 0.5 * (floor(x * 24) % 2))
    c = mix(c, "#8a6a45", ink(0.014 - abs(b + 0.07)))
    c = mix(c, "#8a6a45", ink(0.03 - abs(b - 0.0)))
    q = round(x / 2)
    sx, sy = near(x, 2), near(y - q % 2, 2)
    c = mix(c, "#5d7750", ink(min(0.016 - bend(sx - 0.05 * sin(5 * sy), 0.25 * cos(5 * sy)), 0.55 - abs(sy))))
    for X, Y, A, L, W, K in sprig:
        d, v = leaf(sx - X, sy - Y, A, L, W)
        c = mix(c, K, ink(d))
        c = mix(c, "#4d6643", ink(min(d, 0.007 - abs(v))))

    for X, Y, R in ((0.03, -0.42, 0.17), (-0.2, -0.16, 0.09), (0.2, 0.0, 0.08)):
        c = mix(c, "#c46a70", ink(bloom(sx - X, sy - Y, R, 5, 0.25, 0.4)))
        c = mix(c, "#dd9b98", ink(bloom(sx - X, sy - Y, 0.7 * R, 5, 0.3, 1.0)))
        c = mix(c, "#8e3d49", ink(0.012 - abs(hypot(sx - X, sy - Y) - 0.32 * R)))
        c = mix(c, "#e9c37a", ink(0.14 * R - hypot(sx - X, sy - Y)))
    return c, ink(b)
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=662)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=663)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=664), amount=0.04, freq=4, seed=665)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=666).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0031, tile_size=0.8, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand - 0.25 * p.ink_).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
