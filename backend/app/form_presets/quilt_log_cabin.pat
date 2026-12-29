# Log cabin quilt, 1.2 m across: narrow strips laid round red hearths, light on two sides and dark on two so that diamonds appear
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
    x, y = (x + 0.45) % 4, (y + 0.47) % 4
    i, j = floor(x), floor(y)
    sx, sy = 1 - 2 * (i % 2), 1 - 2 * (j % 2)
    px, py = (x - i - 0.5) * sx, (y - j - 0.5) * sy
    w = 0.1111
    n = floor(max(abs(px), abs(py)) / w + 0.5)
    o, u = (n + 0.5) * w, (n - 0.5) * w
    s, e = 0, o - max(abs(px), abs(py))
    if n > 0:
        if py < -u and px < u:
            s, e = 0, min(min(-u - py, o + py), min(u - px, px + o))
        elif px > u and py < u:
            s, e = 1, min(min(px - u, o - px), min(u - py, py + o))
        elif py > u and px > -u:
            s, e = 2, min(min(py - u, o - py), min(px + u, o - px))
        else:
            s, e = 3, min(min(-u - px, px + o), min(py + u, o - py))
    z = rnd(i * 4 + s, j * 7 + n, 801)
    c = "#a82f2e"
    if n > 0 and s < 2:
        c = mix("#eadfc4", "#d9b98c", z)
    if n > 0 and s > 1:
        c = mix("#2f4458", "#6b3a34", step(0.5, z))
        c = mix(c, "#4f5f45", step(0.75, z))
    c = mix(c, mix("#8f5a44", "#e9dcc0", step(1.5, s)), 0.55 * bit(x, y, floor(6 * rnd(i + n, j + 5 * s, 802)), 0.028))
    q = 9
    puff = smoothstep(e, 0, 0.045) ** 0.6 * (0.35 + 0.65 * smoothstep(abs(q), 0, 0.0315))
    c = c * (0.72 + 0.28 * smoothstep(e, 0, 0.0099))
    dash = ink(0.0045 - abs(q)) * step(0.42, fract((1.3 * x + 0.7 * y) * 24.4))
    return c, puff, dash
p    = drawn()
up   = aniso_noise(scale=(170, 30), octaves=3, gain=0.75, seed=177)
over = aniso_noise(scale=(30, 170), octaves=3, gain=0.75, seed=178)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=179)
puck = warp(fbm(freq=18, octaves=5, gain=0.6, mode="ridged", seed=180), amount=0.02, freq=9, seed=181)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=182)
puff = p.puff.blur(0.0022)
dye  = mix(p.color.blur(0.0006), "#ddd6c8", washed * (0.14 + 0.34 * puck * (1 - 0.5 * puff)))
material(relief=0.0093, tile_size=1.2, base=surface(albedo=mix(dye, "#efeade", 0.85 * p.dash) * (0.66 + 0.2 * up + 0.2 * over + 0.18 * fuzz) * (0.8 + 0.2 * puff), roughness=0.88 + 0.08 * (fuzz - 0.5) - 0 * puff, height=loft * (puff + 0.16 * puck) + 0.25 * hang + 0.025 * (up + over) - 0.04 * p.dash))
