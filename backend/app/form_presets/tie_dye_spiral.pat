# Tie-dye spiral, 1 m across: one big swirl of red, orange, yellow, green and blue arms with white creases, like a festival shirt
creased = 0.5   # creases left by the tying
washed = 0.2   # faded by washing
@pixel(units=1, out="color")
def drawn(x, y):
    px, py = x - 0.5, y - 0.5
    r = hypot(px, py)
    n = fbm(x, y, 0.12, 0.12, 361, 6, 0.6)
    a = atan2(py, px) / 6.28318 + 1.6 * r ** 0.7 + 0.03 * n
    t = fract(a * 2) * 5 + 0.25 * n
    k = floor(t)
    f = t - k
    A, B = "#c5303a", "#e8862e"
    if k == 1:
        A, B = "#e8862e", "#ecce3c"
    if k == 2:
        A, B = "#ecce3c", "#3f9a5a"
    if k == 3:
        A, B = "#3f9a5a", "#2f5fae"
    if k == 4:
        A, B = "#2f5fae", "#7a3a8c"
    if k > 4 or k < 0:
        A, B = "#7a3a8c", "#c5303a"
    c = mix(A, B, smoothstep(f, 0.55, 1.0))
    p = fract(a * 26 + 0.5 * n)
    w = smoothstep(abs(p - 0.5), 0.26, 0.06) * smoothstep(fbm(x, y, 0.2, 0.2, 362, 5, 0.6) + 0.1, -0.2, 0.5)
    c = mix(c, "#ece8e0", 0.85 * w)
    o = smoothstep(r + 0.09 * n, 0.4, 0.52)
    c = mix(c, "#2f4f9a", o)
    c = mix(c, "#ece8e0", 0.6 * o * smoothstep(fbm(x, y, 0.16, 0.16, 363, 6, 0.6), 0.05, 0.5))
    return c
p    = drawn()
up   = aniso_noise(scale=(150, 22), octaves=3, gain=0.75, seed=49)
over = aniso_noise(scale=(22, 150), octaves=3, gain=0.75, seed=50)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=51)
blot = fbm(freq=10, octaves=7, gain=0.7, seed=52)
lay  = folded(count=(3, 4), fold=0.1, rumple=0.6, crumple=0.45, stiff=0.1, seed=53).height
dye  = mix(p.color.blur(0.0014), "#e4dfd3", washed * (0.1 + 0.4 * blot))
material(relief=0.012, tile_size=1, base=surface(albedo=dye * (0.68 + 0.22 * up + 0.22 * over + 0.2 * fuzz), roughness=0.86 + 0.08 * (fuzz - 0.5) + 0.05 * blot, height=creased * lay + 0.05 * (up + over) + 0.03 * fuzz))
