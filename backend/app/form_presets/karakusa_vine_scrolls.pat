# Karakusa, scrolling vines, 50 cm across: white curling tendrils all over bottle green cotton, the old wrapping cloth pattern
washed = 0.3   # faded by washing
creased = 0.8   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def frond(px, py, a, l, w, b):               # leaf along angle a that bows sideways by b: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    v -= 4 * b * u * u
    return 5.2 * w * u * max(1 - u, 0) ** 0.75 - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@pixel(units=4, out="color")
def drawn(x, y):
    c = "#1f5243"
    j = floor(y)
    i = floor(x - 0.5 * (j % 2))
    sd = 1 - 2 * ((i + j) % 2)
    for K in range(-1, 2):
        for I in range(-1, 2):
            m = j + K
            n = round(x - 0.5 * (m % 2) - 0.5) + I
            s = 1 - 2 * ((n + 2 * (m % 4)) % 2)
            px, py = (x - n - 0.5 - 0.5 * (m % 2)) * s, y - m - 0.5
            r, a = hypot(px, py), atan2(py, px)
            t = 6.28318 * rnd(n % 4, m % 4, 621)
            q = near(r - 0.17 * (a + t) / 6.28318, 0.17)
            turns = (r - q) / 0.17
            g = min(0.024 - abs(q), min(0.44 + 0.02 - (r - q), r - q - 0.035))
            g = max(g, 0.045 - r)
            if hypot(px, py) < 0.52:
                c = mix(c, "#e8e6d6", ink(g))
            for V in (0.5, 1.9, 3.3, 4.7):
                u, v = r * cos(a + t + V) - 0.44, r * sin(a + t + V)
                d, w = frond(u, v, 0.9, 0.2, 0.03, 0.04)
                c = mix(c, "#e8e6d6", ink(d))
                c = mix(c, "#e8e6d6", ink(0.03 - hypot(u - 0.075, v - 0.03)))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=372)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=373)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=374)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=375).smoothstep(0.35, 0.72)
lay  = folded(count=(2, 2), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=376).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0085, tile_size=0.5, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
