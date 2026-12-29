# Children's sailing boat print, 50 cm across: small boats with striped sails bobbing on scalloped waves, gulls and flags, blue, red and white
washed = 0.2   # faded by washing
creased = 0.45   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=4, out="color")
def drawn(x, y):
    x, y = (x + 0.2) % 4, (y + 0.35) % 4
    j = floor(y)
    q = 1 - 2 * (j % 2)
    X = x + 0.5 * (j % 2)
    i = floor(X)
    v, u = y - j, X - i - 0.5
    c = "#e9ece6"
    w = v - 0.76 - 0.03 * abs(sin(9.42478 * X))
    a = 0.12 * sin(6.28318 * (i + 0.7 * j) / 4 + 1)
    px, py = u * cos(a) + (v - 0.7) * sin(a), (v - 0.7) * cos(a) - u * sin(a)
    n = (i + 2 * j) % 4
    K = "#c9453c"
    if n == 1:
        K = "#2f5f8c"
    if n == 2:
        K = "#e2a83a"
    if n == 3:
        K = "#3f8f86"
    c = mix(c, "#6b4a34", ink(min(0.01 - abs(px), min(py + 0.55, -py))))
    s1 = min(px - 0.022, min(-0.1 - py, (py + 0.5) * 0.45 - (px - 0.022) * 0.75))
    s2 = min(-0.022 - px, min(-0.1 - py, (py + 0.42) * 0.45 - (-px - 0.022) * 0.85))
    c = mix(c, "#fbf8f0", ink(s1))
    c = mix(c, K, ink(min(s1, 0.022 - abs(near(py, 0.09)))))
    c = mix(c, K, ink(s2))
    c = mix(c, K, ink(min(min(px, 0.1 - px), 0.028 - abs(py + 0.52) - 0.2 * px)))
    h_ = min(0.24 + 0.5 * (-0.05 - py) * 1.0 - abs(px), min(py + 0.07, 0.07 - py))
    c = mix(c, "#4a3328", ink(h_))
    c = mix(c, "#fbf8f0", ink(min(h_, 0.01 - abs(py + 0.035))))
    c = mix(c, "#7fb0c4", ink(w))
    c = mix(c, "#4a86a8", ink(v - 0.86 - 0.03 * abs(sin(9.42478 * X + 1.57))))
    c = mix(c, "#e9ece6", ink(min(0.008 - abs(w - 0.02), 1)))
    g = near(X, 1)
    c = mix(c, "#4a4f58", ink(min(0.007 - abs(v - 0.2 + 0.11 * sqrt(max(1 - ((abs(g) - 0.05) / 0.055) ** 2, 0)) * 0.35), 0.1 - abs(g)) ))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=279)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=280)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=281)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=282).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=283).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0085, tile_size=0.5, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
