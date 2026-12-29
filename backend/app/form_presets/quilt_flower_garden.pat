# Grandmother's flower garden quilt, 1.3 m across: hexagon rosettes with yellow hearts in many small prints, set apart by a white garden path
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
def hexat(x, y, q):                          # nearest point of a six-sided net, step 1, rows q apart: way to it, its column and row
    px, py, ci, cj = 9, 9, 0, 0
    for J in range(2):
        j = floor(y / q) + J
        i = round(x - 0.5 * (j % 2))
        dx, dy = x - i - 0.5 * (j % 2), y - j * q
        if dx * dx + dy * dy < px * px + py * py:
            px, py, ci, cj = dx, dy, i, j
    return px, py, ci, cj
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
@pixel(units=20, out="color puff dash")
def drawn(x, y):
    q0 = 0.833333
    px, py, i, j = hexat(x, y, q0)
    e = 0.5 - max(abs(px), abs(px) * 0.5 + abs(py) * 0.866)
    b = 9
    bi, bj = 0, 0
    cx, cy = i + 0.5 * (j % 2), j * q0
    for K in range(9):
        J = 4 * (floor(cy / (4 * q0)) + floor(K / 3) - 0)
        o = 2 * ((J / 4) % 2)
        I = 4 * (floor((cx - o) / 4) + (K % 3)) + o
        r = hypot(cx - I, (cy - J * q0) * 1.04)
        if r < b:
            b, bi, bj = r, I % 20, J % 24
    c = "#e9e4d8"
    z = rnd(bi, bj, 841)
    if b < 1.3:
        c = mix("#c9566a", "#5f86b0", step(0.2, z))
        c = mix(c, "#8f6aa0", step(0.4, z))
        c = mix(c, "#d9824a", step(0.6, z))
        c = mix(c, "#5f9a7a", step(0.8, z))
        c = mix(c, "#f2ead6", 0.7 * bit(x, y, 1 + floor(5 * rnd(bi, bj, 842)), 0.2 + 0.08 * z))
    if b < 0.4:
        c = "#e2b43c"
    c = c * (0.94 + 0.12 * rnd(i % 20, j % 24, 843))
    q = e - 0.17
    puff = smoothstep(e, 0, 0.2) ** 0.6 * (0.35 + 0.65 * smoothstep(abs(q), 0, 0.14))
    c = c * (0.72 + 0.28 * smoothstep(e, 0, 0.044))
    dash = ink(0.02 - abs(q)) * step(0.42, fract((1.3 * x + 0.7 * y) * 5.5))
    return c, puff, dash
p    = drawn()
up   = aniso_noise(scale=(170, 30), octaves=3, gain=0.75, seed=293)
over = aniso_noise(scale=(30, 170), octaves=3, gain=0.75, seed=294)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=295)
puck = warp(fbm(freq=18, octaves=5, gain=0.6, mode="ridged", seed=296), amount=0.02, freq=9, seed=297)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=298)
puff = p.puff.blur(0.0022)
dye  = mix(p.color.blur(0.0006), "#ddd6c8", washed * (0.14 + 0.34 * puck * (1 - 0.5 * puff)))
material(relief=0.0097, tile_size=1.3, base=surface(albedo=mix(dye, "#efeade", 0.85 * p.dash) * (0.66 + 0.2 * up + 0.2 * over + 0.18 * fuzz) * (0.8 + 0.2 * puff), roughness=0.88 + 0.08 * (fuzz - 0.5) - 0 * puff, height=loft * (puff + 0.16 * puck) + 0.25 * hang + 0.025 * (up + over) - 0.04 * p.dash))
