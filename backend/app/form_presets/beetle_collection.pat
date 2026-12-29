# Beetle collection drawer, 30 cm across: rows of pinned scarabs in metallic green, copper, blue and black on cream card
gloss = 0.7        # metallic gloss
@pixel(units=6, out="height id part a l leg")
def pinned(x, y):
    yy = y * 5 / 6
    i, j = floor(x), floor(yy)
    a, l = x - i - 0.5 + 0.03 * (rnd(i, j, 1841) - 0.5), -(yy - j - 0.5) * 1.2
    k = 0.8 + 0.25 * rnd(i, j, 1842)
    w = 0.9 + 0.25 * rnd(i, j, 1843)
    a, l = a / k, l / k
    s = abs(a) / w
    z, p, lg = 0, 0, 0
    for q in range(3):
        d1, t1 = line(s, l, 0.12, 0.06 - 0.12 * q, 0.35, 0.12 - 0.15 * q)
        d2, t2 = line(s, l, 0.35, 0.12 - 0.15 * q, 0.41, 0.22 - 0.29 * q)
        d = min(d1 - 0.026 + 0.01 * t1, d2 - 0.014 + 0.006 * t2)
        lg = max(lg, smoothstep(d, 0.008, -0.004))
    d1, t1 = line(s, l, 0.05, 0.36, 0.17, 0.48)
    lg = max(lg, smoothstep(d1 - 0.009 - 0.015 * smoothstep(t1, 0.75, 1), 0.006, -0.004))
    if lg > 0:
        z, p = 0.12 * lg, 4
    e1 = 1 - (s / 0.235) ** 2 - ((l + 0.12) / 0.31) ** 2
    e2 = 1 - (s / 0.2) ** 2 - ((l - 0.19) / 0.12) ** 2
    e3 = 1 - (s / 0.11) ** 2 - ((l - 0.33) / 0.07) ** 2
    if e3 > 0:
        z, p = 0.2 + 0.25 * sqrt(e3), 3
    if e2 > 0:
        z, p = 0.2 + 0.4 * sqrt(e2), 2
    if e1 > 0 and l < 0.14:
        z, p = 0.2 + 0.5 * sqrt(e1), 1
    return z, 1 + i + 6 * j, p, s, l, lg
b    = pinned()
r    = tile_random(b.id, seed=1851).value
q    = tile_random(b.id, seed=1852).value
on   = b.part.clamp()
one  = (0.4 - abs(b.part - 1)).threshold(0)
seam = (0.012 - b.a).smoothstep(0, 0.008) * one
line_ = (0.5 + 0.5 * sin(b.a * 190)) * one * q.smoothstep(0.4, 0.45)
hue  = ramp(r, [(0, "#1f6b3a"), (0.18, "#5fae3a"), (0.3, "#c98a2a"), (0.45, "#b0452a"), (0.55, "#7a2f6a"), (0.68, "#2f4fb0"), (0.82, "#1f8a92"), (1, "#3a3638")], interpolation="constant")
body = mix(hue, mix("#2a2628", hue, 0.35), (b.part - 1).clamp() * q.smoothstep(0.3, 0.32)) * (0.8 + 0.4 * b.height)
fine = fbm(freq=100, octaves=4, gain=0.8, seed=1853)
card = mix("#dcd2ba", "#eee7d6", fbm(freq=60, octaves=5, gain=0.75, seed=1854))
shade = b.height.blur(0.008)
head = points(positions=[(0.52, 0.55)], repeat=(6, 5), size=0.0045, profile="dome", softness=0.3).smoothstep(0, 0.4)
col  = mix(card * (1 - 0.35 * shade.clamp()), mix(body, "#2b2422", (b.part - 3).clamp() * 0.85), on)
material(relief=0.045, tile_size=0.3, base=surface(albedo=mix(mix(col, "#201c1c", seam * 0.8), "#d8d4c8", head), roughness=mix(0.9, 0.45 - 0.3 * gloss + 0.1 * fine, on), height=b.height - 0.05 * seam - 0.02 * line_ + 0.12 * head + 0.02 * fine))
