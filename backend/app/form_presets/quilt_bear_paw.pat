# Bear paw quilt, 1.2 m across: four big squares with rows of pointed claws round a cross, green and brown checks on unbleached cotton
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
@pixel(units=16, out="color puff dash")
def drawn(x, y):
    x, y = (x + 1.3) % 16, (y + 1.6) % 16
    i, j = floor(x / 8), floor(y / 8)
    px, py = x - 8 * i - 4, y - 8 * j - 4
    ax, ay = max(abs(px), abs(py)), min(abs(px), abs(py))
    D, F = "#3f5a48", "#7d4a30"
    if (i + j) % 2 == 1:
        D, F = "#7d4a30", "#3f5a48"
    c, e, q = "#e4d8bd", 9, 9
    if ax > 3.5:
        c = mix("#b5a27c", "#e9dfc6", 0.4 * bit(x, y, 5, 0.3))
        e = ax - 3.5
    elif ay < 0.5:
        e = min(0.5 - ay, 3.5 - ax)
        if ax < 0.5:
            c, e = F, 0.5 - ax
        else:
            e = min(e, ax - 0.5)
    elif ax < 2.5:
        c = mix(D, "#e4d8bd", 0.7 * bit(x, y, 3, 0.4))
        e = min(min(ay - 0.5, 2.5 - ax), 9)
        q = abs(ax - 1.5) + abs(ay - 1.5) - 0.6
    elif ay > 2.5:
        e = min(ay - 2.5, 3.5 - ax)
    else:
        f = ay - 0.5
        k = floor(f)
        f = f - k
        g = ax - 2.5
        e = min(min(min(f, 1 - f), min(g, 1 - g)), abs(f - g) * 0.7071)
        if g < f:
            c = mix(F, "#e4d8bd", 0.6 * bit(x, y, 1, 0.3))
    puff = smoothstep(e, 0, 0.42) ** 0.6 * (0.35 + 0.65 * smoothstep(abs(q), 0, 0.294))
    c = c * (0.72 + 0.28 * smoothstep(e, 0, 0.0924))
    dash = ink(0.042 - abs(q)) * step(0.42, fract((1.3 * x + 0.7 * y) * 2.62))
    return c, puff, dash
p    = drawn()
up   = aniso_noise(scale=(170, 30), octaves=3, gain=0.75, seed=488)
over = aniso_noise(scale=(30, 170), octaves=3, gain=0.75, seed=489)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=490)
puck = warp(fbm(freq=18, octaves=5, gain=0.6, mode="ridged", seed=491), amount=0.02, freq=9, seed=492)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=493)
puff = p.puff.blur(0.0022)
dye  = mix(p.color.blur(0.0006), "#ddd6c8", washed * (0.14 + 0.34 * puck * (1 - 0.5 * puff)))
material(relief=0.0093, tile_size=1.2, base=surface(albedo=mix(dye, "#efeade", 0.85 * p.dash) * (0.66 + 0.2 * up + 0.2 * over + 0.18 * fuzz) * (0.8 + 0.2 * puff), roughness=0.88 + 0.08 * (fuzz - 0.5) - 0 * puff, height=loft * (puff + 0.16 * puck) + 0.25 * hang + 0.025 * (up + over) - 0.04 * p.dash))
