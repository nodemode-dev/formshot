# Honed cylinder wall, 5 cm across: flat grey plateaus crossed by oil grooves at a steady angle, each scratch of its own depth, one bright score
hatch = 0.6        # depth of the grooves
@pixel(units=4, out="g k")
def form(x, y):
    best, who = 0, 0
    for s in range(2):
        for n in range(2):
            fr = 9 + 14 * n
            c = (y + (1 - 2 * s) * x * 0.5) * fr * 2 / 2
            c = c + 0.12 * noise(x, y, 0.9, 0.9, 154 + s)
            i = floor(c)
            per = 2 * fr
            w = rnd(i % per, 3 + n, 161 + 10 * s)
            e = abs(c - i - 0.5) * 2
            g = smoothstep(e, 0.15 + 0.75 * w, 0) * (0.2 + 0.8 * rnd(i % per, 5, 168 + s)) * (1 - 0.45 * n)
            best = max(best, g)
    return best, who
m    = form()
grit = fbm(freq=120, octaves=4, gain=0.9, seed=175)
soft = fbm(freq=4, octaves=7, gain=0.64, seed=182)
score = scratches(count=5, length=(0.2, 0.5), width=0.004, angle=90, angle_spread=6, seed=189)
pore = scatter(count=420, size=0.004, scale=(0.3, 1), softness=1, rough=1, outline="natural", seed=196)
glaze = (soft - 0.55).smoothstep(0, 0.2) * 0.5
material(relief=0.004, tile_size=0.05, base=surface(albedo=mix(mix("#a6a8a9", "#d3d5d5", 0.5 * grit + 0.5 * soft), "#75736f", (m.g * 0.75 + pore.height * 0.6).clamp()), metallic=1, roughness=0.24 + 0.2 * m.g + 0.1 * grit - 0.1 * glaze, height=0.85 - hatch * m.g - 0.4 * pore.height - 0.4 * score))
