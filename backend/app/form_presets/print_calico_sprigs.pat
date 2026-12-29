# Calico, tiny sprigs, 20 cm across: close-set sprigs of three berries and two leaves on madder brown with pin dots, old dress cotton
washed = 0.3   # faded by washing
creased = 0.6   # creases from handling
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
@pixel(units=8, out="color")
def drawn(x, y):
    q = floor(x)
    Y = y + 0.5 * (q % 2)
    j = floor(Y)
    f = 1 - 2 * ((q + j) % 2)
    px, py = (x - q - 0.5) * f, Y - j - 0.5
    c = "#6b2c24"
    c = mix(c, "#dfcda6", ink(0.028 - hypot(near(x, 0.25), near(y + 0.125, 0.25))))
    c = mix(c, "#6b2c24", ink(0.44 - hypot(px, py * 1.05)))
    c = mix(c, "#e6d6ae", ink(min(0.022 - abs(px - 0.35 * py * py), 0.33 - abs(py))))
    for A, L, W, V in ((-0.5, 0.4, 0.1, 0.2), (3.6, 0.4, 0.1, 0.12)):
        d, v = leaf(px, py - V, A, L, W)
        c = mix(c, "#c2c478", ink(d))
        c = mix(c, "#6b2c24", ink(min(d, 0.012 - abs(v))))
    for X, V, W in ((0.02, -0.3, 0.13), (0.22, -0.13, 0.11), (-0.2, -0.1, 0.11)):
        c = mix(c, "#e6d6ae", ink(W - hypot(px - X, py - V)))
        c = mix(c, "#e0694a", ink(0.72 * W - hypot(px - X, py - V)))
        c = mix(c, "#f0e2ba", ink(0.022 - hypot(px - X + 0.02, py - V + 0.02)))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=340)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=341)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=342)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=343).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=344).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0054, tile_size=0.2, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
