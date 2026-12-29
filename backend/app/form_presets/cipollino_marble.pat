# Cipollino marble, 2 m across: onion marble: silky white and sea-green layers running in long folded waves with dark mica threads

wave = 0.5         # height of the waves
@pixel(units=6, out="t")
def onion(x, y, k):
    a = 6.2832 / 6
    return y + k * (0.8 * sin(a * x + 0.7 * sin(a * y)) + 0.3 * sin(a * 3 * x + 1.5 * sin(a * y + 2)) * (0.5 + 0.5 * noise(x, y, 3, 2, 1071))) + 0.04 * fbm(x, y, 0.9, 0.5, 1072, 4)
@pixel(units=6, out="broad thin mica")
def skins(x, y, t):
    return noise(x, t, 3, 0.3, 1073), noise(x, t, 2, 0.07, 1074), noise(x, t, 1.2, 0.03, 1075)
s = skins(onion(k=wave))
d = fine_detail(size=0.012, specks=0.4, pits=0.05, seed=1076)
stone = ramp(0.5 + 0.5 * s.broad + 0.2 * s.thin, [(0.1, "#5c7a68"), (0.32, "#8ba593"), (0.5, "#c3cfc0"), (0.68, "#ebe8dd"), (0.95, "#d5dccd")])
stone = mix(stone, "#3f5a4c", (s.mica * (0.8 - s.broad)).smoothstep(0.25, 0.6) * 0.75) * (0.7 + 0.6 * d.tone)
material(relief=0.0006, tile_size=2, base=surface(albedo=stone, roughness=0.14 + 0.1 * d.tone, height=0.5 + 0.1 * d.height))
