# Chidori, plovers over waves, 40 cm across: plump little birds skimming in rows over curling wave lines, white on slate blue
washed = 0.2   # faded by washing
creased = 0.4   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def leaf(px, py, a, l, w):                   # pointed leaf from 0, 0 along angle a: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    return 4 * w * u * (1 - u) - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@helper
def oval(px, py, a, l, w):                   # ellipse round 0, 0, half length l, half width w
    u, v = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
    return (1 - hypot(u / l, v / w)) * min(l, w)
@helper
def bend(d, slope):                          # distance to a curve from its height and its slope
    return abs(d) / sqrt(1 + slope * slope)
@helper
def frond(px, py, a, l, w, b):               # leaf along angle a that bows sideways by b: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    v -= 4 * b * u * u
    return 5.2 * w * u * max(1 - u, 0) ** 0.75 - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@pixel(units=4, out="color")
def drawn(x, y):
    c = "#3f5a78"
    j = floor(y)
    q = 1 - 2 * (j % 2)
    X = x + 0.25 * (j % 2)
    v = y - j
    w = v - 0.78 - 0.09 * abs(sin(3.14159 * X)) * -1
    s = 0
    for k in range(3):
        e = v - 0.86 + 0.13 * abs(sin(3.14159 * (X + 0.04 * k))) ** 0.7 - 0.07 * k
        c = mix(c, "#e6e9e6", (1 - 0.25 * k) * ink(0.014 - bend(e, 0.4 * cos(3.14159 * (X + 0.04 * k)))))
    i = floor(X * 1)
    px, py = (X - i - 0.5) * q, v - 0.36 + 0.07 * (i % 2)
    a = 0.35 * (rnd(i % 4, j, 521) - 0.3)
    u, w = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
    c = mix(c, "#e6e9e6", ink(oval(u, w, 0, 0.17, 0.115)))
    c = mix(c, "#e6e9e6", ink(0.082 - hypot(u - 0.13, w + 0.055)))
    d, z = frond(u + 0.02, w + 0.02, -2.0, 0.28, 0.05, 0.02)
    c = mix(c, "#3f5a78", ink(d + 0.014))
    c = mix(c, "#e6e9e6", ink(d))
    d, z = frond(u + 0.0, w + 0.03, -2.65, 0.27, 0.045, 0.02)
    c = mix(c, "#3f5a78", ink(d + 0.014))
    c = mix(c, "#e6e9e6", ink(d))
    d, z = leaf(u + 0.12, w, 3.0, 0.16, 0.03)
    c = mix(c, "#e6e9e6", ink(d))
    c = mix(c, "#d98a4a", ink(min(0.022 - abs(w + 0.05) - 0.35 * (u - 0.2), u - 0.2)))
    c = mix(c, "#2b3440", ink(0.015 - hypot(u - 0.155, w + 0.07)))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=901)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=902)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=903)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=904).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=905).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0076, tile_size=0.4, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
