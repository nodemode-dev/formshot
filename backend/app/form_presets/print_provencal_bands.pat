# Provencal print cotton, 50 cm across: sunny yellow with bands of little drops, olives and garlands between blue and red ruled borders
washed = 0.3   # faded by washing
creased = 0.4   # creases from handling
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
@helper
def bend(d, slope):                          # distance to a curve from its height and its slope
    return abs(d) / sqrt(1 + slope * slope)
@pixel(units=6, out="color")
def drawn(x, y):
    x, y = (x + 0.45) % 6, (y + 0.1) % 6
    c = "#e8b33a"
    X = x - 3 * floor(x / 3)
    i, j = floor(x * 2), floor(y * 2)
    px, py = near(X - 0.9, 0.6), near(y - 0.25 * (round((X - 0.9) / 0.6) % 2), 0.5)
    if abs(X - 0.9) < 0.9:
        d = min(0.13 * sqrt(clamp(0.7 - py * 4, 0, 2)) - abs(px - 0.6 * (0.12 - py) ** 2 * step(py, 0.12)), 0.17 + py)
        d = min(d, 0.15 - hypot(px, 0.62 * py - 0.03))
        c = mix(c, "#23427d", ink(d))
        c = mix(c, "#f0e4c0", ink(d - 0.022))
        c = mix(c, "#b83a30", ink(d - 0.042))
        c = mix(c, "#4f6b35", ink(0.02 - hypot(near(X - 0.6, 0.6), near(y - 0.25 * (round((X - 0.9) / 0.6) % 2), 0.5))))
    u = X - 2.4
    c = mix(c, "#23427d", ink(0.6 - abs(u)))
    c = mix(c, "#f0e4c0", ink(0.018 - abs(abs(u) - 0.55)))
    c = mix(c, "#b83a30", ink(0.03 - abs(abs(u) - 0.47)))
    c = mix(c, "#e8b33a", ink(min(0.022 - abs(near(y, 0.1)), 0.018 - abs(abs(u) - 0.47))))
    v = 0.13 * sin(6.28318 * y)
    c = mix(c, "#8fa552", ink(0.014 - bend(u - v, 0.82 * cos(6.28318 * y))))
    for k in range(4):
        V = 0.25 * k
        s = 1 - 2 * (k % 2)
        e, w = leaf(u - 0.13 * sin(6.28318 * V), near(y - V, 1), 1.57 - 1.57 * s + 0.6, 0.24, 0.045)
        c = mix(c, "#8fa552", ink(e))
        c = mix(c, "#e8b33a", ink(bloom(u - 0.13 * s * (k % 2) * 0 - 0.2 * s * -1, near(y - V - 0.12, 1), 0.085, 5, 0.3, 0)))
        c = mix(c, "#b83a30", ink(0.03 - hypot(u + 0.2 * s, near(y - V - 0.12, 1))))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=796)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=797)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=798)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=799).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=800).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0085, tile_size=0.5, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
