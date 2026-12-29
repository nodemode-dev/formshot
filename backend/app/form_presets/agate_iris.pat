# Iris agate, 8 cm across: thin slice against the light: clear stone whose hair-fine bands split it into rainbow arcs

rainbow = 0.65     # strength of the rainbow
@pixel(units=3, out="t w")
def arc(x, y):
    a = 6.2832 / 3
    c = 0.55 * abs(sin(a * 0.5 * (x + 0.25 * sin(a * y)))) ** 0.8
    t = y - 0.9 * c + 0.12 * sin(a * 2 * x + 1) + 0.02 * fbm(x, y, 0.4, 0.4, 2031, 3)
    return t, abs(c)
g = arc()
bow = fract(g.t * 1.0 + 0.1)
d = fine_detail(size=0.015, specks=0.2, pits=0.03, seed=2032)
cloud = fbm(freq=4, octaves=6, gain=0.5, seed=2033)
@pixel(units=3, out="hair")
def hair_(x, y, t):
    return 0.5 + 0.5 * noise(0.5, t, 3, 0.022, 2034)
h = hair_(g.t)
hue = ramp(bow, [(0, "#d8d2c6"), (0.12, "#8a5fa8"), (0.24, "#4a6fc0"), (0.36, "#3fa79c"), (0.47, "#7fbf5a"), (0.58, "#e3cf52"), (0.69, "#e08a3f"), (0.8, "#c9506a"), (0.92, "#d8d2c6"), (1, "#d8d2c6")])
clear = mix("#b9b2a5", "#e9e4d8", cloud)
stone = mix(clear, hue, rainbow * cloud.smoothstep(0.25, 0.5)) * (0.7 + 0.45 * h) * (0.85 + 0.3 * d.tone)
material(relief=0.0004, tile_size=0.08, base=surface(albedo=stone, roughness=0.06 + 0.05 * h, height=0.5 + 0.06 * d.height))
