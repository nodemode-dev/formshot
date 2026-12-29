# Double wedding ring quilt, 1 m across: linked rings pieced from small wedges of old prints on white, corner squares where they cross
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
    c = "#ece6d8"
    e, n, q = 9, 0, 9
    for K in range(4):
        X, Y = floor(x) + (K % 2), floor(y) + floor(K / 2)
        px, py = x - X, y - Y
        r, a = hypot(px, py), atan2(py, px)
        d = 0.105 - abs(r - 0.625)
        e = min(e, abs(d))
        if d > 0:
            n += 1
            s = 6.28318 / 24
            k = floor(a / s + 24)
            e = min(e, min(fract(a / s), 1 - fract(a / s)) * s * r)
            z = rnd(k % 24 + 30 * (X % 2), Y % 2, 821)
            c = mix("#c96a6a", "#6f9bb8", step(0.25, z))
            c = mix(c, "#e0b354", step(0.5, z))
            c = mix(c, "#7fa07a", step(0.75, z))
            c = mix(c, "#f2ead8", 0.75 * bit(x, y, 1 + (k * 7 + X) % 5, 0.032))
    if n > 1:
        c = mix("#b5404a", "#3f5f8a", step(0.5, (floor(2 * x) + floor(2 * y)) % 2))
    if n == 0:
        px, py = near(x, 1), near(y, 1)
        q = min(abs(near(px + py, 0.25)), abs(near(px - py, 0.25))) * 0.7
    puff = smoothstep(e, 0, 0.05) ** 0.6 * (0.35 + 0.65 * smoothstep(abs(q), 0, 0.035))
    c = c * (0.72 + 0.28 * smoothstep(e, 0, 0.011))
    dash = ink(0.005 - abs(q)) * step(0.42, fract((1.3 * x + 0.7 * y) * 22))
    return c, puff, dash
p    = drawn()
up   = aniso_noise(scale=(170, 30), octaves=3, gain=0.75, seed=224)
over = aniso_noise(scale=(30, 170), octaves=3, gain=0.75, seed=225)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=226)
puck = warp(fbm(freq=18, octaves=5, gain=0.6, mode="ridged", seed=227), amount=0.02, freq=9, seed=228)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=229)
puff = p.puff.blur(0.0022)
dye  = mix(p.color.blur(0.0006), "#ddd6c8", washed * (0.14 + 0.34 * puck * (1 - 0.5 * puff)))
material(relief=0.0085, tile_size=1, base=surface(albedo=mix(dye, "#efeade", 0.85 * p.dash) * (0.66 + 0.2 * up + 0.2 * over + 0.18 * fuzz) * (0.8 + 0.2 * puff), roughness=0.88 + 0.08 * (fuzz - 0.5) - 0 * puff, height=loft * (puff + 0.16 * puck) + 0.25 * hang + 0.025 * (up + over) - 0.04 * p.dash))
