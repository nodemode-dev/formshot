# Tulip and carnation print, 60 cm across: slim tulips and serrated carnations in pointed ogees, red, turquoise and cobalt on white
washed = 0.15   # faded by washing
creased = 0.35   # creases from handling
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
def bend(d, slope):                          # distance to a curve from its height and its slope
    return abs(d) / sqrt(1 + slope * slope)
@helper
def frond(px, py, a, l, w, b):               # leaf along angle a that bows sideways by b: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    v -= 4 * b * u * u
    return 5.2 * w * u * max(1 - u, 0) ** 0.75 - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@pixel(units=2, out="color")
def drawn(x, y):
    c = "#ebe7dc"
    for k in range(2):
        q, py = near(x - 0.5 * k, 1) * 2, near(y - k, 2)
        s = abs(q)
        fr = 0.5 * (1 + cos(3.14159 * py))
        e = bend(s - fr, 1.57 * sin(3.14159 * py))
        c = mix(c, "#2a4f94", ink(0.07 - e))
        c = mix(c, "#ebe7dc", ink(0.028 - abs(near(py + 0.1, 0.2)) - 9 * step(0.028, e)))
        c = mix(c, "#2a4f94", ink(0.008 - abs(e - 0.09)))
    for k in range(2):
        q, py = near(x - 0.5 * k, 1) * 2, near(y - k, 2)
        s = abs(q)
        if k == 0:
            for A, L, W, K in ((-1.05, 0.52, 0.09, "#c2352f"), (-1.35, 0.56, 0.1, "#dc5a45"), (-1.5708, 0.6, 0.085, "#c2352f")):
                d, v = leaf(s, py - 0.18, A, L, W)
                c = mix(c, "#ebe7dc", ink(d + 0.014))
                c = mix(c, K, ink(d))
            c = mix(c, "#2f8f94", ink(min(0.016 - s, min(py - 0.15, 0.62 - py))))
            d, v = frond(s, py - 0.62, -0.95, 0.42, 0.05, -0.03)
            c = mix(c, "#2f8f94", ink(d))
            c = mix(c, "#ebe7dc", ink(min(d, 0.006 - abs(v))))
            c = mix(c, "#2a4f94", ink(0.045 - hypot(q, py - 0.18)))
        else:
            r, a = hypot(q, py - 0.12), atan2(q, 0.12 - py)
            f = 0.46 + 0.05 * abs(near(a * 5, 1)) * 2 - r
            c = mix(c, "#c2352f", ink(min(f, (1.0 - abs(a)) * r)))
            c = mix(c, "#ebe7dc", ink(min(min(0.012 - abs(near(a, 0.4)) * r, r - 0.16), f - 0.05)))
            c = mix(c, "#ebe7dc", ink(min(0.012 - abs(r - 0.36 - 0.03 * abs(near(a * 5, 1))), (0.95 - abs(a)) * r)))
            c = mix(c, "#2a4f94", ink(min(0.16 - r, (1.1 - abs(a)) * r)))
            c = mix(c, "#2f8f94", ink(min(0.016 - s, min(py - 0.1, 0.62 - py))))
            d, v = frond(s, py - 0.55, -0.6, 0.36, 0.045, -0.03)
            c = mix(c, "#2f8f94", ink(d))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=409)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=410)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=411)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=412).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=413).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0093, tile_size=0.6, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
