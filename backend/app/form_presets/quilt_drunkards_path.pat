# Drunkard's path quilt, 1 m across: quarter circles pieced in squares and turned so that a staggering road winds across, two blues and white
loft = 0.6   # thickness of the wadding
washed = 0.2   # softened and faded by washing
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@helper
def bit(x, y, k, s):                         # small prints of patchwork cotton, s big: 0 plain, 1 dots, 2 stripes, 3 checks, 4 sprigs, 5 pins
    u, v = near(x, s), near(y, s)
    if k < 0.5:
        return 0
    if k < 1.5:
        return ink(0.24 * s - hypot(u, near(y - 0.5 * s * (round(x / s) % 2), s)))
    if k < 2.5:
        return 0.8 * ink(0.2 * s - abs(u))
    if k < 3.5:
        return 0.4 * ink(0.25 * s - abs(u)) + 0.4 * ink(0.25 * s - abs(v))
    if k < 4.5:
        return ink(bloom(u, near(y - 0.5 * s * (round(x / s) % 2), s), 0.34 * s, 5, 0.45, 0))
    return 0.7 * ink(0.07 * s - abs(near(x + y, s)) * 0.7)
@pixel(units=8, out="color puff dash")
def drawn(x, y):
    x, y = (x + 0.35) % 8, (y + 0.4) % 8
    i, j = floor(x), floor(y)
    f, g = x - i, y - j
    k = (i + j) % 2
    if (abs(i % 4 - 1.5) > 1) == (abs(j % 4 - 1.5) > 1):
        g = 1 - g
    else:
        f = 1 - f
    r = hypot(f, g)
    d = 0.7 - r
    A, B = "#e8e4d8", "#2f4f86"
    z = rnd(i, j, 831)
    B = mix("#2c4a80", "#5f86b8", step(0.6, z))
    s = step(0, d)
    if k == 1:
        s = 1 - s
    c = mix(mix(A, "#b9c6d6", 0.4 * bit(x, y, 1 + 4 * step(0.5, z), 0.13)), mix(B, A, 0.6 * bit(x, y, floor(5.9 * rnd(i, j, 832)), 0.15)), s)
    e = min(min(min(f, 1 - f), min(g, 1 - g)), abs(d))
    q = 0.42 - r
    if d < 0:
        q = r - 0.98
    puff = smoothstep(e, 0, 0.13) ** 0.6 * (0.35 + 0.65 * smoothstep(abs(q), 0, 0.091))
    c = c * (0.72 + 0.28 * smoothstep(e, 0, 0.0286))
    dash = ink(0.013 - abs(q)) * step(0.42, fract((1.3 * x + 0.7 * y) * 8.46))
    return c, puff, dash
p    = drawn()
up   = aniso_noise(scale=(170, 30), octaves=3, gain=0.75, seed=669)
over = aniso_noise(scale=(30, 170), octaves=3, gain=0.75, seed=670)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=671)
puck = warp(fbm(freq=18, octaves=5, gain=0.6, mode="ridged", seed=672), amount=0.02, freq=9, seed=673)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=674)
puff = p.puff.blur(0.0022)
dye  = mix(p.color.blur(0.0006), "#ddd6c8", washed * (0.14 + 0.34 * puck * (1 - 0.5 * puff)))
material(relief=0.0085, tile_size=1, base=surface(albedo=mix(dye, "#efeade", 0.85 * p.dash) * (0.66 + 0.2 * up + 0.2 * over + 0.18 * fuzz) * (0.8 + 0.2 * puff), roughness=0.88 + 0.08 * (fuzz - 0.5) - 0 * puff, height=loft * (puff + 0.16 * puck) + 0.25 * hang + 0.025 * (up + over) - 0.04 * p.dash))
