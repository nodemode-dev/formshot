# Lone star quilt, 1.4 m across: one huge eight-pointed star of small diamonds, rings of red, orange, yellow and blue, on calm muslin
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
@pixel(units=1, out="color puff dash")
def drawn(x, y):
    px, py = x - 0.5, y - 0.5
    r, a = hypot(px, py), atan2(py, px) + 6.28318
    s = floor(a / 0.785398)
    a = a - 0.785398 * s
    L = 0.265
    t = r * sin(a) / 0.707107
    u = r * cos(a) - t * 0.707107
    u, t = u / L, t / L
    c, e, q = "#e6dcc4", 9, 9
    if u < 1 and t < 1:
        I, J = floor(u * 6), floor(t * 6)
        n = I + J
        f, g = u * 6 - I, t * 6 - J
        e = min(min(f, 1 - f), min(g, 1 - g)) * L / 6 * 0.7071
        k = n % 6
        c = "#9c2f33"
        if k == 1:
            c = "#cf5a35"
        if k == 2:
            c = "#e59a3c"
        if k == 3:
            c = "#ecce74"
        if k == 4:
            c = "#5f8fae"
        if k == 5:
            c = "#2f4a78"
        c = mix(c, "#f2e8d0", 0.5 * bit(x, y, 1 + (n * 2) % 5, 0.011))
    else:
        e = min(abs(max(u, t) - 1) * L * 0.7071, 0.05)
        q = min(abs(near(px + py, 0.0625)), abs(near(px - py, 0.0625))) * 0.7
        m = 0.5 - max(abs(px), abs(py))
        ux, uy = abs(px) - 0.405, abs(py) - 0.405
        d = bloom(ux, uy, 0.062, 8, 0.3, 0)
        if d > 0:
            c = mix("#9c2f33", "#e59a3c", step(hypot(ux, uy), 0.022))
            q = 9
            e = d
    puff = smoothstep(e, 0, 0.022) ** 0.6 * (0.35 + 0.65 * smoothstep(abs(q), 0, 0.0154))
    c = c * (0.72 + 0.28 * smoothstep(e, 0, 0.00484))
    dash = ink(0.0022 - abs(q)) * step(0.42, fract((1.3 * x + 0.7 * y) * 50))
    return c, puff, dash
p    = drawn()
up   = aniso_noise(scale=(170, 30), octaves=3, gain=0.75, seed=175)
over = aniso_noise(scale=(30, 170), octaves=3, gain=0.75, seed=176)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=177)
puck = warp(fbm(freq=18, octaves=5, gain=0.6, mode="ridged", seed=178), amount=0.02, freq=9, seed=179)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=180)
puff = p.puff.blur(0.0022)
dye  = mix(p.color.blur(0.0006), "#ddd6c8", washed * (0.14 + 0.34 * puck * (1 - 0.5 * puff)))
material(relief=0.0101, tile_size=1.4, base=surface(albedo=mix(dye, "#efeade", 0.85 * p.dash) * (0.66 + 0.2 * up + 0.2 * over + 0.18 * fuzz) * (0.8 + 0.2 * puff), roughness=0.88 + 0.08 * (fuzz - 0.5) - 0 * puff, height=loft * (puff + 0.16 * puck) + 0.25 * hang + 0.025 * (up + over) - 0.04 * p.dash))
