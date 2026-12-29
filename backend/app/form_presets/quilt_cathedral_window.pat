# Cathedral window quilt, 60 cm across: folded muslin squares with curved frames opening on bright prints like stained glass, deep and soft
loft = 0.7   # thickness of the wadding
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
    x, y = (x + 0.13) % 4, (y + 0.21) % 4
    a, b = (x + y), (x - y)
    i, j = floor(a), floor(b)
    u, v = a - i - 0.5, b - j - 0.5
    m, n = max(abs(u), abs(v)), min(abs(u), abs(v))
    f = 0.17 * (1 - (2 * n) ** 2) + 0.012
    d = 0.5 - m - f
    z = rnd((i + j) % 8, (i - j) % 8, 851)
    c = "#ddd2ba"
    if d > 0:
        c = mix("#b53a46", "#2f6f8f", step(0.2, z))
        c = mix(c, "#d9952f", step(0.4, z))
        c = mix(c, "#4f8a5a", step(0.6, z))
        c = mix(c, "#6a4a86", step(0.8, z))
        c = mix(c, "#f0e4c4", 0.7 * bit(x, y, 1 + floor(5 * fract(z * 13)), 0.055))
    e = min(abs(d), 0.5 - m)
    if d < 0:
        e = e * 1.7 + 0.02
    q = d + 0.022
    if d > 0:
        q = 9
    puff = smoothstep(e, 0, 0.08) ** 0.6 * (0.35 + 0.65 * smoothstep(abs(q), 0, 0.056))
    c = c * (0.72 + 0.28 * smoothstep(e, 0, 0.0176))
    dash = ink(0.008 - abs(q)) * step(0.42, fract((1.3 * x + 0.7 * y) * 13.8))
    return c, puff, dash
p    = drawn()
up   = aniso_noise(scale=(170, 30), octaves=3, gain=0.75, seed=905)
over = aniso_noise(scale=(30, 170), octaves=3, gain=0.75, seed=906)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=907)
puck = warp(fbm(freq=18, octaves=5, gain=0.6, mode="ridged", seed=908), amount=0.02, freq=9, seed=909)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=910)
puff = p.puff.blur(0.0022)
dye  = mix(p.color.blur(0.0006), "#ddd6c8", washed * (0.14 + 0.34 * puck * (1 - 0.5 * puff)))
material(relief=0.0093, tile_size=0.6, base=surface(albedo=mix(dye, "#efeade", 0.85 * p.dash) * (0.66 + 0.2 * up + 0.2 * over + 0.18 * fuzz) * (0.8 + 0.2 * puff), roughness=0.88 + 0.08 * (fuzz - 0.5) - 0 * puff, height=loft * (puff + 0.16 * puck) + 0.25 * hang + 0.025 * (up + over) - 0.04 * p.dash))
