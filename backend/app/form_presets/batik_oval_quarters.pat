# Batik, four-oval palm fruit, 30 cm across: ovals meeting four by four with a cross of dots in every star, brown, black and cream wax-resist cotton
crackle = 0.5   # veins where the wax broke
washed = 0.25   # faded by washing
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def oval(px, py, a, l, w):                   # ellipse round 0, 0, half length l, half width w
    u, v = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
    return (1 - hypot(u / l, v / w)) * min(l, w)
@pixel(units=6, out="color f")
def drawn(x, y):
    u, v = (x + y) / 2, (x - y) / 2
    c = "#59331d"
    i, j = round(x), round(y)
    px, py = x - i, y - j
    ax, ay = abs(px), abs(py)
    d = -1
    qx, qy = near(x - 0.5, 1), near(y, 1)
    for k in range(4):
        X, Y = 0.25 * (1 - 2 * (k % 2)), 0.25 * (1 - 2 * floor(k / 2))
        A = 0.7854
        if X * Y < 0:
            A = -0.7854
        e = oval(px - X, py - Y, A, 0.31, 0.165)
        if e > d:
            d = e
            qx, qy = (px - X) * cos(A) + (py - Y) * sin(A), (py - Y) * cos(A) - (px - X) * sin(A)
    c = mix(c, "#e8d7ae", ink(d))
    c = mix(c, "#2d2422", ink(d - 0.03))
    c = mix(c, "#b0743a", ink(d - 0.05))
    c = mix(c, "#e8d7ae", ink(min(0.018 - abs(qy), 0.13 - abs(qx))))
    c = mix(c, "#e8d7ae", ink(0.022 - hypot(abs(qx) - 0.17, qy)))
    for X, Y in ((0.5, 0), (0, 0.5)):
        r = hypot(near(x - X, 1), near(y - Y, 1))
        m = min(abs(near(x - X, 1)), abs(near(y - Y, 1)))
        c = mix(c, "#e8d7ae", ink(0.022 - hypot(abs(near(x - X, 1)) + abs(near(y - Y, 1)) - 0.1, m)))
        c = mix(c, "#e8d7ae", ink(0.02 - r))
    f = smoothstep(c[0], 90, 210)
    return c, f
p    = drawn()
net  = fractures(mode="network", scale=18, width=0.0024, width_var=0.9, wiggle=0.6, branches=0.9, seed=785).depth
blot = fbm(freq=9, octaves=7, gain=0.68, seed=786)
up   = aniso_noise(scale=(170, 26), octaves=3, gain=0.75, seed=787)
over = aniso_noise(scale=(26, 170), octaves=3, gain=0.75, seed=788)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=789)
hang = fbm(freq=3, octaves=4, gain=0.42, seed=790)
vein = net.smoothstep(0.15, 0.6) * p.f * crackle * (0.5 + blot).clamp()
dye  = mix(p.color.blur(0.0009) * (0.8 + 0.35 * blot), "#dcd4c2", washed * (0.1 + 0.3 * blot))
material(relief=0.0066, tile_size=0.3, base=surface(albedo=mix(dye, "#4a3020", (1.5 * vein).clamp()) * (0.72 + 0.2 * up + 0.2 * over + 0.16 * fuzz), roughness=0.84 + 0.1 * (fuzz - 0.5) + 0.05 * blot, height=0.5 * hang + 0.05 * (up + over) + 0.03 * fuzz))
