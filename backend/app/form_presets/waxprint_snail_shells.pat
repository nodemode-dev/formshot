# Wax print cotton, spiral shells, 70 cm across: huge ribbed spiral shells in purple and yellow with a speckled lime ground, broken dye lines
crackle = 0.6   # veins where the wax broke
washed = 0.25   # faded by washing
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
@pixel(units=2, out="color f")
def drawn(x, y):
    c = "#b9c23f"
    c = mix(c, "#4a2a63", ink(0.013 - hypot(near(x, 0.0625), near(y - 0.03125 * (round(x * 16) % 2), 0.0625))))
    for k in range(2):
        px, py = near(x - 0.5 - k, 2) * (1 - 2 * k), near(y - 0.5 - k, 2)
        r, a = hypot(px, py), atan2(py, px)
        g = log(max(r, 0.004) / 0.62) / 0.24 + a / 6.28318
        n = floor(g)
        t = g - n
        out_ = g - a / 6.28318 * 1 
        lim = step(n, -0.5)
        e = mix("#e9b731", "#f0e2b4", smoothstep(t, 0.1, 0.9))
        q = a + 6.28318 * n
        rib = abs(sin(9 * a + 2.2 * t))
        e = mix(e, "#4a2a63", ink((0.45 * t - rib + 0.12) * 0.09 * (r + 0.03)))
        e = mix(e, "#4a2a63", ink((0.09 - min(t, 1 - t)) * r * 0.24))
        e = mix(e, "#c0432f", ink((0.07 - abs(t - 0.22)) * r * 0.24))
        d = 0.62 * exp(0.24 * (0 - a / 6.28318)) - r
        c = mix(c, "#f0e2b4", ink(d + 0.035))
        c = mix(c, "#4a2a63", ink(d + 0.018))
        c = mix(c, e, ink(d))
        px, py = near(x - 0.5 - k, 2), near(y - 1.5 - k, 2)
        for A in (0, 1.0472, 2.0944, 3.1416, 4.1888, 5.236):
            e2, v = leaf(px, py, A + 0.5, 0.33, 0.055)
            c = mix(c, "#4a2a63", ink(e2 + 0.014))
            c = mix(c, "#c0432f", ink(e2))
            c = mix(c, "#f0e2b4", ink(min(e2, 0.008 - abs(v))))
        c = mix(c, "#e9b731", ink(0.06 - hypot(px, py)))
    f = smoothstep(c[0], 60, 225) * 0.6
    return c, f
p    = drawn()
net  = fractures(mode="network", scale=9, width=0.0024, width_var=0.9, wiggle=0.6, branches=0.9, seed=840).depth
blot = fbm(freq=9, octaves=7, gain=0.68, seed=841)
up   = aniso_noise(scale=(170, 26), octaves=3, gain=0.75, seed=842)
over = aniso_noise(scale=(26, 170), octaves=3, gain=0.75, seed=843)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=844)
hang = fbm(freq=3, octaves=4, gain=0.42, seed=845)
vein = net.smoothstep(0.15, 0.6) * p.f * crackle * (0.5 + blot).clamp()
dye  = mix(p.color.blur(0.0009) * (0.8 + 0.35 * blot), "#dcd4c2", washed * (0.1 + 0.3 * blot))
material(relief=0.01, tile_size=0.7, base=surface(albedo=mix(dye, "#4a2f63", (1.5 * vein).clamp()) * (0.72 + 0.2 * up + 0.2 * over + 0.16 * fuzz), roughness=0.84 + 0.1 * (fuzz - 0.5) + 0.05 * blot, height=0.5 * hang + 0.05 * (up + over) + 0.03 * fuzz))
