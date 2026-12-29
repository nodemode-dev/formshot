# Jaguar fur, 40 cm across: large angular rosettes with dots inside, close packed on deep gold, short glossy coat
black = 0.9        # depth of the markings
@pixel(units=5, out="mark inner")
def rosettes(x, y):
    wx, wy = x + 0.12 * noise(x, y, 0.6, 0.6, 41), y + 0.12 * noise(x, y, 0.6, 0.6, 42)
    d, who = cells(wx, wy, 0.95, 43)
    cut = 0.03 * fbm(x, y, 0.16, 0.16, 44, 3)
    band = smoothstep(abs(d + cut - 0.145), 0.075, 0.05) * smoothstep(noise(x, y, 0.3, 0.3, 45), -0.55, -0.4)
    dots = 0
    for g in range(9):
        i, j = floor(x * 2) + g % 3 - 1, floor(y * 2) + floor(g / 3) - 1
        u, v = i % 10, j % 10
        q = hypot(x * 2 - i - 0.2 - 0.6 * rnd(u, v, 46), y * 2 - j - 0.2 - 0.6 * rnd(u, v, 47)) + cut * 2
        dots = max(dots, smoothstep(q, 0.17, 0.1) * (rnd(u, v, 48) > 0.1))
    return max(band, dots * smoothstep(d, 0.2, 0.25)), smoothstep(d, 0.12, 0.2)
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=51) - 0.5, 0.35 * (fbm(freq=4, octaves=3, gain=0.5, seed=52) - 0.5))
hair = warp(aniso_noise(scale=(240, 18), octaves=3, gain=0.75, seed=53), by=flow, amount=0.06)
tuft = warp(aniso_noise(scale=(48, 12), octaves=3, gain=0.6, seed=54), by=flow, amount=0.06)

r    = rosettes()
mark = warp(r.mark, by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.025)
gold = mix(mix("#e2b264", "#bd7c2f", r.inner * 0.75), "#8f5a22", 0.35 * tuft)
col  = mix(gold * (0.6 + 0.75 * hair), mix("#2a2523", "#4d4540", hair), mark * black)
material(relief=0.01, tile_size=0.4, base=surface(albedo=col, roughness=0.55 + 0.2 * tuft, height=0.55 * hair + 0.35 * tuft))
