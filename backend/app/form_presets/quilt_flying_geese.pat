# Flying geese quilt, 1.1 m across: columns of large triangles chasing up and down between plain strips, indigo, madder and mustard prints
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
@pixel(units=4, out="color puff dash")
def drawn(x, y):
    x, y = (x + 0.31) % 4, (y + 0.22) % 4
    i = floor(x)
    u = x - i - 0.5
    sd = 1 - 2 * (i % 2)
    c, e, q = "#e6dcc6", 0.5 - abs(u), 9
    Y = y * 2.5 * sd
    j = floor(Y)
    v = Y - j
    if abs(u) < 0.39:
        k = (j * sd + 40 + i * 3) % 10
        z = rnd(k, i, 811)
        g = v * 0.39 - abs(u)
        e = min(abs(g) * 0.716, min(min(v, 1 - v) * 0.4, 0.39 - abs(u)))
        c = mix("#2f4a70", "#a8452f", step(0.4, z))
        c = mix(c, "#cf9a3a", step(0.7, z))
        c = mix(c, "#e8ddc4", 0.8 * bit(x, y, 1 + floor(5 * rnd(k, i, 812)), 0.05))
        if g < 0:
            c = mix("#e9e0cb", "#c9b48f", 0.5 * bit(x, y, 1 + 3 * step(0.5, rnd(k, i, 813)), 0.045))
        q = g * 0.716 - 0.05
    else:
        e = abs(u) - 0.39
        c = mix("#7a2f2c", "#d9a68a", 0.55 * bit(x, y, 4, 0.055))
        q = 0.11 - abs(near(x, 1)) - 0.055 + 0.055 * sin(12.566 * y)
    puff = smoothstep(e, 0, 0.07) ** 0.6 * (0.35 + 0.65 * smoothstep(abs(q), 0, 0.049))
    c = c * (0.72 + 0.28 * smoothstep(e, 0, 0.0154))
    dash = ink(0.007 - abs(q)) * step(0.42, fract((1.3 * x + 0.7 * y) * 15.7))
    return c, puff, dash
p    = drawn()
up   = aniso_noise(scale=(170, 30), octaves=3, gain=0.75, seed=775)
over = aniso_noise(scale=(30, 170), octaves=3, gain=0.75, seed=776)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=777)
puck = warp(fbm(freq=18, octaves=5, gain=0.6, mode="ridged", seed=778), amount=0.02, freq=9, seed=779)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=780)
puff = p.puff.blur(0.0022)
dye  = mix(p.color.blur(0.0006), "#ddd6c8", washed * (0.14 + 0.34 * puck * (1 - 0.5 * puff)))
material(relief=0.0089, tile_size=1.1, base=surface(albedo=mix(dye, "#efeade", 0.85 * p.dash) * (0.66 + 0.2 * up + 0.2 * over + 0.18 * fuzz) * (0.8 + 0.2 * puff), roughness=0.88 + 0.08 * (fuzz - 0.5) - 0 * puff, height=loft * (puff + 0.16 * puck) + 0.25 * hang + 0.025 * (up + over) - 0.04 * p.dash))
