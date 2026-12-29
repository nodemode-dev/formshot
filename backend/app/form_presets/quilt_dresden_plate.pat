# Dresden plate quilt, 1.1 m across: plates of twenty pointed petals in feed-sack prints round plain centres, sewn on white squares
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
@pixel(units=2, out="color puff dash")
def drawn(x, y):
    x, y = (x + 0.33) % 2, (y + 0.3) % 2
    px, py = near(x - 0.5, 1), near(y - 0.5, 1)
    r, a = hypot(px, py), atan2(py, px)
    s = 6.28318 / 20
    k = floor(a / s + 20)
    f = fract(a / s) - 0.5
    top = 0.43 - 0.1 * abs(f)
    c = mix("#ece7da", "#d9cdb4", 0.4 * bit(x, y, 1, 0.045))
    e, q = min(0.5 - max(abs(px), abs(py)), abs(r - top)), 9
    q = r - 0.47
    if r < top:
        z = rnd(k % 20, floor(x) + 2 * floor(y), 871)
        c = mix("#d9798a", "#7fa9c9", step(0.2, z))
        c = mix(c, "#e6bf5a", step(0.4, z))
        c = mix(c, "#8fb58a", step(0.6, z))
        c = mix(c, "#b58fc0", step(0.8, z))
        c = mix(c, "#f6f0e2", 0.75 * bit(x, y, 1 + floor(5 * fract(z * 19)), 0.035))
        e = min(min((0.5 - abs(f)) * s * r, top - r), abs(r - 0.13))
        q = 9
    if r < 0.13:
        c, e = "#c94f4a", 0.13 - r
        q = r - 0.08
    puff = smoothstep(e, 0, 0.045) ** 0.6 * (0.35 + 0.65 * smoothstep(abs(q), 0, 0.0315))
    c = c * (0.72 + 0.28 * smoothstep(e, 0, 0.0099))
    dash = ink(0.0045 - abs(q)) * step(0.42, fract((1.3 * x + 0.7 * y) * 24.4))
    return c, puff, dash
p    = drawn()
up   = aniso_noise(scale=(170, 30), octaves=3, gain=0.75, seed=610)
over = aniso_noise(scale=(30, 170), octaves=3, gain=0.75, seed=611)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=612)
puck = warp(fbm(freq=18, octaves=5, gain=0.6, mode="ridged", seed=613), amount=0.02, freq=9, seed=614)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=615)
puff = p.puff.blur(0.0022)
dye  = mix(p.color.blur(0.0006), "#ddd6c8", washed * (0.14 + 0.34 * puck * (1 - 0.5 * puff)))
material(relief=0.0089, tile_size=1.1, base=surface(albedo=mix(dye, "#efeade", 0.85 * p.dash) * (0.66 + 0.2 * up + 0.2 * over + 0.18 * fuzz) * (0.8 + 0.2 * puff), roughness=0.88 + 0.08 * (fuzz - 0.5) - 0 * puff, height=loft * (puff + 0.16 * puck) + 0.25 * hang + 0.025 * (up + over) - 0.04 * p.dash))
