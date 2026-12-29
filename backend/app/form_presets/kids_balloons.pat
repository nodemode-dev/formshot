# Children's hot-air balloon print, 60 cm across: striped hot-air balloons with little baskets floating between soft clouds on pale blue
washed = 0.2   # faded by washing
creased = 0.45   # creases from handling
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=2, out="color")
def drawn(x, y):
    c = mix("#bcd8e4", "#d3e5e8", 0.5 + 0.5 * sin(3.14159 * y))
    for k in range(2):
        for X, Y, S in ((0.0, 1.02, 1), (0.52, 0.2, 0.7)):
            for U, V, W in ((-0.13, 0, 0.055), (-0.05, -0.04, 0.08), (0.05, -0.02, 0.07), (0.13, 0.005, 0.05)):
                c = mix(c, "#f1f0ea", ink(min(W * S - hypot(near(x - X - U * S - k, 2), near(y - Y - V * S - k, 2)), 0.03 * S - near(y - Y - k, 2))))
    for k in range(4):
        X, Y = 0.5 + (k % 2), 0.42 + floor(k / 2) + 0.5 * (k % 2)
        S = 1 - 0.28 * ((k * 3) % 4 == 1)
        px, py = near(x - X, 2) / S, near(y - Y, 2) / S
        K, L = "#d9574a", "#f3d9a0"
        if k == 1:
            K, L = "#3f7f9c", "#e8efe4"
        if k == 2:
            K, L = "#eaa23c", "#c9483f"
        if k == 3:
            K, L = "#5f9a72", "#f0d27a"
        w = 0.27 * sqrt(clamp(1 - ((py + 0.03) / 0.27) ** 2, 0, 1))
        if py > -0.03:
            w = 0.27 * (1 - 0.72 * smoothstep(py, -0.03, 0.34))
        d = min(w - abs(px), min(py + 0.3, 0.3 - py)) * S
        g = asin(clamp(px / max(w, 0.01), -1, 1)) / 3.14159
        e = mix(K, L, step(0.5, fract(g * 4 + 0.25)))
        e = mix(e, "#6b4a3a", 0.35 * smoothstep(px / max(w, 0.01), 0.3, 1.0))
        c = mix(c, "#6b4a3a", ink(min(0.005 - abs(abs(px) - 0.06 + 0.1 * (py - 0.3)), min(py - 0.28, 0.42 - py)) * S))
        c = mix(c, e, ink(d))
        c = mix(c, "#f3ead2", ink(min(d, 0.018 * S - abs(py - 0.06 - 0.03 * cos(px * 12)) * S)))
        c = mix(c, "#8f6238", ink(min(0.052 - abs(px) - 0.15 * (py - 0.44), 0.035 - abs(py - 0.44)) * S))
        c = mix(c, "#5f3d22", ink(min(0.056 - abs(px), 0.008 - abs(py - 0.41)) * S))
    return c
p    = drawn()
up   = aniso_noise(scale=(160, 24), octaves=3, gain=0.75, seed=520)
over = aniso_noise(scale=(24, 160), octaves=3, gain=0.75, seed=521)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=522)
yarn = 0.5 * up + 0.5 * over
age  = fbm(freq=5, octaves=6, gain=0.62, seed=523).smoothstep(0.35, 0.72)
lay  = folded(count=(3, 3), fold=0.12, rumple=0.6, crumple=0.25, stiff=0.12, seed=524).height
dye  = mix(p.color.blur(0.0007), "#e2ddd2", washed * (0.12 + 0.3 * age + 0.25 * (yarn - 0.4)).clamp())
material(relief=0.0093, tile_size=0.6, base=surface(albedo=dye * (0.66 + 0.36 * yarn + 0.26 * fuzz), roughness=0.88 + 0.1 * (yarn - 0.5), height=creased * lay + 0.05 * yarn + 0.03 * fuzz))
