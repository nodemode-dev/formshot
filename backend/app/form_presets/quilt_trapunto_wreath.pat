# Trapunto quilt, stuffed wreath, 60 cm across: white on white: a wreath of padded feathers and a stuffed flower raised over close diagonal quilting
loft = 0.7   # thickness of the wadding
washed = 0.05   # softened and faded by washing
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def leaf(px, py, a, l, w):                   # pointed leaf from 0, 0 along angle a: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    return 4 * w * u * (1 - u) - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@pixel(units=2, out="color puff dash")
def drawn(x, y):
    h_, f = 0, 0
    c = "#eae6dc"
    for k in range(2):
        px, py = near(x - 0.5 - k, 2), near(y - 0.5 - k, 2)
        r, a = hypot(px, py), atan2(py, px)
        for S in (-1, 1):
            n = 18
            s = 6.28318 / n
            w = a + S * 2.4 * (r - 0.42)
            q = near(w, s)
            u, v = S * (r - 0.42), r * sin(q)
            d = min(0.066 * sqrt(clamp(1 - ((u - 0.085) / 0.095) ** 2, 0, 1)) - abs(v), 0.18 - u)
            h_ = max(h_, smoothstep(d, 0, 0.045))
            f = max(f, ink(d + 0.012))
        d = bloom(px, py, 0.2, 8, 0.25, 0)
        e = 0.062 - r
        h_ = max(h_, max(smoothstep(d, 0, 0.05) * smoothstep(r, 0.06, 0.09) * (0.5 + 0.5 * abs(cos(4 * a))), smoothstep(e, 0, 0.04)))
        f = max(f, ink(d + 0.012))
        px, py = near(x - 1.5 - k, 2), near(y - 0.5 - k, 2)
        for A in (0.7854, 2.3562, 3.927, 5.4978):
            d, v = leaf(px, py, A, 0.42, 0.1)
            h_ = max(h_, smoothstep(d, 0, 0.045) * smoothstep(abs(v), 0.0, 0.03))
            f = max(f, ink(d + 0.012))
        d = 0.06 - hypot(px, py)
        h_ = max(h_, smoothstep(d, 0, 0.045))
    g = min(abs(near(x + y, 0.1)), abs(near(x - y, 0.1))) * 0.7
    puff = mix(0.34 * smoothstep(g, 0, 0.035), h_, f)
    dash = ink(0.0035 - g) * (1 - f) * step(0.42, fract((1.3 * x + 0.7 * y) * 18))
    return c, puff, dash
p    = drawn()
up   = aniso_noise(scale=(170, 30), octaves=3, gain=0.75, seed=543)
over = aniso_noise(scale=(30, 170), octaves=3, gain=0.75, seed=544)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=545)
puck = warp(fbm(freq=18, octaves=5, gain=0.6, mode="ridged", seed=546), amount=0.02, freq=9, seed=547)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=548)
puff = p.puff.blur(0.0022)
dye  = mix(p.color.blur(0.0006), "#ddd6c8", washed * (0.14 + 0.34 * puck * (1 - 0.5 * puff)))
material(relief=0.0101, tile_size=0.6, base=surface(albedo=mix(dye, "#efeade", 0.85 * p.dash) * (0.66 + 0.2 * up + 0.2 * over + 0.18 * fuzz) * (0.8 + 0.2 * puff), roughness=0.74 + 0.08 * (fuzz - 0.5) - 0.15 * puff, height=loft * (puff + 0.16 * puck) + 0.25 * hang + 0.025 * (up + over) - 0.04 * p.dash))
