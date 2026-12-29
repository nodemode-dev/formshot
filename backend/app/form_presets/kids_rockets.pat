# Children's space print, 60 cm across: red and white rockets with flames, ringed planets, moons and stars on deep navy
washed = 0.2   # faded by washing
creased = 0.45   # creases from handling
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
def oval(px, py, a, l, w):                   # ellipse round 0, 0, half length l, half width w
    u, v = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
    return (1 - hypot(u / l, v / w)) * min(l, w)
@pixel(units=2, out="color")
def drawn(x, y):
    c = "#26304f"
    i, j = floor(x * 7), floor(y * 7)
    px, py = x * 7 - i - 0.3 - 0.4 * rnd(i, j, 651), y * 7 - j - 0.3 - 0.4 * rnd(i, j, 652)
    c = mix(c, "#efe3b4", ink((0.13 * (0.35 + 0.65 * abs(cos(2.5 * atan2(py, px))) ** 3) - hypot(px, py)) / 7 - 9 * step(0.6, rnd(i, j, 653))))
    for k in range(2):
        A = 0.5 - 1.0 * k
        px, py = near(x - 0.5 - k, 2), near(y - 0.5 - k, 2)
        u, v = px * cos(A) + py * sin(A), py * cos(A) - px * sin(A)
        s = abs(u)
        d, w = leaf(s - 0.02, v - 0.18, 0.95, 0.24, 0.07)
        c = mix(c, "#d9483f", ink(d))
        c = mix(c, "#eaa23c", ink(min(0.075 - s - 0.45 * (v - 0.26), v - 0.24)))
        c = mix(c, "#f4dc7a", ink(min(0.045 - s - 0.45 * (v - 0.26), v - 0.24)))
        b = 0.13 * sqrt(clamp((v + 0.42) / 0.3, 0, 1)) * (1 - 0.35 * smoothstep(v, 0, 0.28)) - s
        b = min(b, min(0.26 - v, v + 0.42))
        c = mix(c, "#f0ece0", ink(b))
        c = mix(c, "#d9483f", ink(min(b, max(-0.24 - v, v - 0.2))))
        c = mix(c, "#9aa4b8", 0.5 * ink(min(b, u - 0.05)))
        c = mix(c, "#4a7fa8", ink(0.06 - hypot(u, v + 0.1)))
        c = mix(c, "#26304f", ink(0.009 - abs(hypot(u, v + 0.1) - 0.062)))
        px, py = near(x - 1.5 - k, 2), near(y - 0.5 - k, 2)
        r = hypot(px, py)
        K, L = "#e08a5a", "#f2c48a"
        if k == 1:
            K, L = "#6fae9f", "#cfe4cc"
        g = px * 0.94 + py * 0.34
        f = py * 0.94 - px * 0.34
        ring = min(0.022 - abs(oval(g, f, 0, 0.36, 0.09)) , 1)
        c = mix(c, "#efe3b4", ink(min(ring, 0.0 - f)))
        c = mix(c, K, ink(0.22 - r))
        c = mix(c, L, ink(min(0.22 - r, 0.026 - abs(near(f + 0.03 * sin(9 * g), 0.13)))))
        c = mix(c, "#26304f", 0.35 * ink(min(0.22 - r, hypot(px + 0.09, py + 0.09) - 0.24)))
        c = mix(c, "#efe3b4", ink(min(ring, f)))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=144)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=145)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=146)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=147).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=148).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0093, tile_size=0.6, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
