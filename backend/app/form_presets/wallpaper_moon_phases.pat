# Moon phase wallpaper, 70 cm across: moons waxing and waning down each strip with thin rings, stars and dots between, plum night
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=8, out="color")
def drawn(x, y):
    c = "#3a2c42"
    q = round(x / 2)
    px, j = near(x, 2), floor(y)
    py, n = y - j - 0.5, (j + 4 * (q % 2)) % 8
    r = hypot(px, py)
    k = cos(0.7854 * n)
    e = k * sqrt(max(0.1225 - py * py, 0))
    lit = px - e
    if n > 4:
        lit = -k * -1 * sqrt(max(0.1225 - py * py, 0)) * -1 - px
    if n == 0:
        lit = -1
    f = 0.35 - r
    c = mix(c, "#4a3a52", ink(f))
    c = mix(c, "#57465f", 0.7 * ink(f) * smoothstep(fbm(x, y, 0.3, 0.3, 151, 4), 0, 0.3))
    m = mix("#e9dfc2", "#c4b591", smoothstep(fbm(x, y, 0.22, 0.22, 152, 5), 0.0, 0.35))
    c = mix(c, m, ink(min(f, lit)))
    c = mix(c, "#c9a86a", ink(0.008 - abs(r - 0.42)))
    c = mix(c, "#c9a86a", ink(min(0.007 - abs(px), abs(py) - 0.42)))
    sx, sy = near(x - 1, 2), near(y, 1)
    c = mix(c, "#c9a86a", ink(0.1 * (0.16 + 0.84 * abs(cos(2 * atan2(sy, sx))) ** 7) - hypot(sx, sy)))
    c = mix(c, "#c9a86a", ink(0.02 - hypot(sx, near(y - 0.5, 1))))
    c = mix(c, "#c9a86a", ink(0.008 - hypot(near(sx, 0.5) , near(y - 0.25, 0.5)) - 9 * step(abs(sx), 0.1)))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=228)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=229)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=230), amount=0.04, freq=4, seed=231)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=232).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0029, tile_size=0.7, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
