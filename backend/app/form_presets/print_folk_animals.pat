# Folk animal print, bright beasts, 60 cm across: flat dreamlike deer, birds and hares filled with stripes, flowering twigs between them, one colour each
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
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
beasts = [
    (0.25, 0.55, 0.63, 0.52, 0.11, "#d8432f"), (0.65, 0.5, 0.75, 0.28, 0.055, "#d8432f"), (0.75, 0.26, 0.85, 0.3, 0.042, "#d8432f"),
    (0.21, 0.58, 0.18, 0.85, 0.024, "#d8432f"), (0.3, 0.58, 0.31, 0.85, 0.024, "#d8432f"), (0.61, 0.58, 0.6, 0.85, 0.024, "#d8432f"),
    (0.68, 0.55, 0.72, 0.84, 0.024, "#d8432f"), (0.74, 0.22, 0.67, 0.05, 0.012, "#d8432f"), (0.7, 0.12, 0.8, 0.05, 0.011, "#d8432f"),
    (0.68, 0.08, 0.58, 0.03, 0.011, "#d8432f"), (0.15, 0.49, 0.09, 0.43, 0.025, "#d8432f"), (1.37, 0.5, 1.55, 0.48, 0.12, "#2f6fb0"),
    (1.59, 0.4, 1.64, 0.33, 0.06, "#2f6fb0"), (1.67, 0.33, 1.75, 0.35, 0.013, "#2f6fb0"), (1.29, 0.5, 1.07, 0.38, 0.035, "#2f6fb0"),
    (1.29, 0.52, 1.05, 0.5, 0.035, "#2f6fb0"), (1.29, 0.54, 1.07, 0.62, 0.035, "#2f6fb0"), (1.45, 0.6, 1.43, 0.74, 0.013, "#2f6fb0"),
    (1.52, 0.6, 1.52, 0.74, 0.013, "#2f6fb0"), (1.62, 0.28, 1.6, 0.2, 0.014, "#2f6fb0"), (1.65, 0.28, 1.66, 0.19, 0.014, "#2f6fb0"), (0.58, 1.5, 0.4, 1.48, 0.12, "#e58a2a"),
    (0.36, 1.4, 0.31, 1.33, 0.06, "#e58a2a"), (0.28, 1.33, 0.2, 1.35, 0.013, "#e58a2a"), (0.66, 1.5, 0.88, 1.38, 0.035, "#e58a2a"), (0.66, 1.52, 0.9, 1.5, 0.035, "#e58a2a"),
    (0.66, 1.54, 0.88, 1.62, 0.035, "#e58a2a"), (0.5, 1.6, 0.52, 1.74, 0.013, "#e58a2a"), (0.43, 1.6, 0.43, 1.74, 0.013, "#e58a2a"),
    (0.33, 1.28, 0.35, 1.2, 0.014, "#e58a2a"), (0.3, 1.28, 0.29, 1.19, 0.014, "#e58a2a"), (1.64, 1.57, 1.42, 1.53, 0.12, "#8a3f94"), (1.36, 1.45, 1.3, 1.4, 0.065, "#8a3f94"),
    (1.33, 1.35, 1.4, 1.15, 0.026, "#8a3f94"), (1.29, 1.35, 1.28, 1.13, 0.026, "#8a3f94"), (1.7, 1.65, 1.6, 1.75, 0.035, "#8a3f94"),
    (1.4, 1.61, 1.34, 1.75, 0.026, "#8a3f94"), (1.46, 1.63, 1.42, 1.75, 0.024, "#8a3f94"), (1.77, 1.53, 1.79, 1.51, 0.035, "#8a3f94")]
twig = [
    (0.95, 0.85, -1.671, 0.5, "#3f8a5a"), (1.95, 1.15, -1.421, 0.42, "#3f8a5a"), (1.05, 1.9, -1.371, 0.4, "#c9407a"), (0.02, 0.95, -1.671, 0.55, "#c9407a"),
    (1.25, 1.02, 0.15, 0.45, "#d9a02c"), (0.3, 1.05, 0.1, 0.45, "#2f6fb0"), (0.25, 0.05, 0.1, 0.4, "#d9a02c"), (1.3, 0.02, 0.05, 0.4, "#d8432f")]
@pixel(units=2, out="color")
def drawn(x, y):
    c = "#efe9da"
    for X, Y, A, L, K in twig:
        px, py = near(x - X, 2), near(y - Y, 2)
        u, v = px * cos(A) + py * sin(A), py * cos(A) - px * sin(A)
        c = mix(c, K, ink(min(0.008 - abs(v - 0.05 * sin(9 * u)), min(u, L - u))))
        for N in (0.25, 0.5, 0.75):
            d, w = leaf(u - N * L, abs(v - 0.05 * sin(9 * N * L)), 0.8, 0.12, 0.028)
            c = mix(c, K, ink(d))
        c = mix(c, K, ink(bloom(u - L, v - 0.05 * sin(9 * L), 0.07, 6, 0.35, 0)))
        c = mix(c, "#efe9da", ink(0.02 - hypot(u - L, v - 0.05 * sin(9 * L))))
    e = -9
    for X, Y, X1, Y1, W, K in beasts:
        d, t = line(near(x - X, 2), near(y - Y, 2), 0, 0, X1 - X, Y1 - Y)
        e = max(e, W - d)
        c = mix(c, K, ink(W - d))
    c = mix(c, "#efe9da", ink(min(e - 0.03, 0.006 - abs(near(x + 0.5 * y + 0.02 * sin(20 * y), 0.05)))))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=807)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=808)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=809)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=810).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=811).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0093, tile_size=0.6, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
