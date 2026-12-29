# Children's dinosaur print, 50 cm across: long-necks, plated and two-legged dinosaurs in friendly colours with footprints and ferns on oatmeal
washed = 0.2   # faded by washing
creased = 0.45   # creases from handling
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
bones = [
    (0.344, 0.526, 0.63, 0.526, 0.13, "#5f9a7a"), (0.682, 0.474, 0.838, 0.214, 0.049, "#5f9a7a"), (0.838, 0.188, 0.929, 0.201, 0.042, "#5f9a7a"),
    (0.266, 0.539, -0.046, 0.656, 0.039, "#5f9a7a"), (0.37, 0.604, 0.37, 0.76, 0.044, "#5f9a7a"), (0.63, 0.604, 0.63, 0.76, 0.044, "#5f9a7a"),
    (0.474, 0.63, 0.474, 0.747, 0.036, "#5f9a7a"), (0.721, 0.591, 0.721, 0.747, 0.036, "#5f9a7a"), (1.37, 0.526, 1.63, 0.539, 0.143, "#e08a4a"),
    (1.734, 0.578, 1.851, 0.604, 0.055, "#e08a4a"), (1.266, 0.552, 0.98, 0.63, 0.039, "#e08a4a"), (1.37, 0.63, 1.37, 0.76, 0.044, "#e08a4a"),
    (1.63, 0.63, 1.63, 0.76, 0.044, "#e08a4a"), (0.448, 1.5, 0.578, 1.37, 0.111, "#d9654f"), (0.63, 1.266, 0.786, 1.253, 0.072, "#d9654f"),
    (0.37, 1.552, 0.032, 1.682, 0.046, "#d9654f"), (0.474, 1.578, 0.539, 1.695, 0.046, "#d9654f"), (0.539, 1.695, 0.474, 1.773, 0.031, "#d9654f"),
    (0.604, 1.552, 0.63, 1.76, 0.039, "#d9654f"), (0.669, 1.448, 0.747, 1.474, 0.018, "#d9654f"), (1.344, 1.526, 1.63, 1.526, 0.13, "#5b86a8"),
    (1.682, 1.474, 1.838, 1.214, 0.049, "#5b86a8"), (1.838, 1.188, 1.929, 1.201, 0.042, "#5b86a8"), (1.266, 1.539, 0.954, 1.656, 0.039, "#5b86a8"),
    (1.37, 1.604, 1.37, 1.76, 0.044, "#5b86a8"), (1.63, 1.604, 1.63, 1.76, 0.044, "#5b86a8"), (1.474, 1.63, 1.474, 1.747, 0.036, "#5b86a8"),
    (1.721, 1.591, 1.721, 1.747, 0.036, "#5b86a8")]
@pixel(units=2, out="color")
def drawn(x, y):
    c = "#ece4d2"
    c = mix(c, "#d3c6a8", ink(0.035 - hypot(near(x, 0.5), near(y - 0.98 + 0.04 * (round(x * 2) % 2), 1))))
    for A in (-0.7, 0, 0.7):
        c = mix(c, "#d3c6a8", ink(0.013 - hypot(near(x, 0.5) - 0.045 * sin(A), near(y - 0.98 + 0.04 * (round(x * 2) % 2), 1) + 0.05 * cos(A))))
    for K in range(-2, 4):
        px, py = near(x - 1.5 - 0.0975 * K, 2), near(y - 0.396 + 0.026 * (1 - (K - 0.3) ** 2 * 0.4), 2)
        d = 0.065 - abs(px) * 1.1 - abs(py) * 0.62 + 0.0156 * (2 - abs(K))
        c = mix(c, "#c4563a", ink(d * 0.8))
    for X, Y, X1, Y1, W, K in bones:
        d, t = line(near(x - X, 2), near(y - Y, 2), 0, 0, X1 - X, Y1 - Y)
        c = mix(c, K, ink(W - d))
    px, py = near(x, 1) , near(y - 0.5, 1)
    for X, Y in ((0.890, 0.181), (1.864, 0.597), (0.786, 1.240), (1.890, 1.181)):
        c = mix(c, "#2e3236", ink(0.015 - hypot(near(x - X, 2), near(y - Y, 2))))
    for X, Y, K in ((0.396, 0.474, "#a9cdb0"), (0.526, 0.565, "#a9cdb0"), (0.318, 0.565, "#a9cdb0"), (1.396, 0.565, "#f2c58a"), (1.552, 0.500, "#f2c58a"), (0.474, 1.448, "#efa98f"), (0.396, 1.526, "#efa98f"), (1.396, 1.500, "#a9c6da"), (1.552, 1.552, "#a9c6da")):
        c = mix(c, K, ink(0.036 - hypot(near(x - X, 2), near(y - Y, 2))))
    for A in (-2.3, -1.57, -0.84):
        d, v = frond(near(x - 1.0, 1), near(y - 0.98, 1), A, 0.2, 0.035, 0.0)
        c = mix(c, "#8fae7a", ink(d))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=865)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=866)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=867)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=868).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=869).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0085, tile_size=0.5, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
