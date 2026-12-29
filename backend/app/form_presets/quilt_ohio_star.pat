# Ohio star quilt, 1.1 m across: nine-patch stars with quartered triangles in navy and rust, printed centres, sashing with corner stones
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
@pixel(units=3, out="color puff dash")
def drawn(x, y):
    x, y = (x + 0.3) % 3, (y + 0.33) % 3
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    m = max(abs(px), abs(py))
    c, e, q = "#e9dfc8", 0.5 - m, 9
    z = (i + j) % 3
    D = "#2f4364"
    if z == 1:
        D = "#a5482f"
    if z == 2:
        D = "#5f6b3f"
    if m > 0.42:
        e = min(m - 0.42, 0.5 - m + 0.08)
        c = mix("#c9a877", "#f0e6cc", 0.5 * bit(x, y, 5, 0.03))
        if min(abs(px), abs(py)) > 0.42:
            c = D
            e = min(abs(px), abs(py)) - 0.42
        else:
            e = min(e, 0.42 - min(abs(px), abs(py)))
    else:
        s = 0.28
        I, J = floor(px / s + 0.5), floor(py / s + 0.5)
        u, v = px - I * s, py - J * s
        e = 0.14 - max(abs(u), abs(v))
        if I == 0 and J == 0:
            c = mix(D, "#ecdcb8", 0.8 * bit(x, y, 4, 0.05))
            q = hypot(u, v) - 0.09
        elif abs(I) + abs(J) == 2:
            c = mix("#e9dfc8", "#c9b78f", 0.6 * bit(x, y, 1, 0.03))
            q = (u + v) * 0.7
        else:
            e = min(e, min(abs(u + v), abs(u - v)) * 0.7071)
            if (abs(u) > abs(v)) == (J == 0):
                c = mix("#e9dfc8", "#c9b78f", 0.6 * bit(x, y, 1, 0.03))
            else:
                c = mix(D, "#e9dfc8", 0.5 * bit(x, y, 5, 0.034))
    puff = smoothstep(e, 0, 0.05) ** 0.6 * (0.35 + 0.65 * smoothstep(abs(q), 0, 0.035))
    c = c * (0.72 + 0.28 * smoothstep(e, 0, 0.011))
    dash = ink(0.005 - abs(q)) * step(0.42, fract((1.3 * x + 0.7 * y) * 22))
    return c, puff, dash
p    = drawn()
up   = aniso_noise(scale=(170, 30), octaves=3, gain=0.75, seed=387)
over = aniso_noise(scale=(30, 170), octaves=3, gain=0.75, seed=388)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=389)
puck = warp(fbm(freq=18, octaves=5, gain=0.6, mode="ridged", seed=390), amount=0.02, freq=9, seed=391)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=392)
puff = p.puff.blur(0.0022)
dye  = mix(p.color.blur(0.0006), "#ddd6c8", washed * (0.14 + 0.34 * puck * (1 - 0.5 * puff)))
material(relief=0.0089, tile_size=1.1, base=surface(albedo=mix(dye, "#efeade", 0.85 * p.dash) * (0.66 + 0.2 * up + 0.2 * over + 0.18 * fuzz) * (0.8 + 0.2 * puff), roughness=0.88 + 0.08 * (fuzz - 0.5) - 0 * puff, height=loft * (puff + 0.16 * puck) + 0.25 * hang + 0.025 * (up + over) - 0.04 * p.dash))
