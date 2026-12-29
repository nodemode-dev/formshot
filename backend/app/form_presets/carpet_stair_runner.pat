# Stair runner carpet, 70 cm across: narrow runner with striped borders and a small trellis in the middle, edges of the wooden stair showing at both sides, navy and cream
worn = 0.35        # worn paler along the middle
@pixel(units=128, out="height id color wood")
def runner(x, y):
    i, j = floor(x), floor(y)
    e = min(i, 127 - i)
    a, b = x - i - 0.5, y - j - 0.5
    z = sqrt(max(1 - 2.6 * (a * a + b * b), 0))
    if e < 10:
        return 0.0, 0, "#8a6240", 1
    c = "#25324f"
    if e < 12 or (e >= 17 and e < 19) or (e >= 28 and e < 30):
        c = "#d9cba9"
    if e >= 19 and e < 28:
        c = "#8a2f30"
        if abs(e - 23.5) + abs(j % 8 - 3.5) < 3.2:
            c = "#d9cba9"
    if e >= 30:
        p, q = (i - 64) % 17 - 8, j % 16 - 7.5
        t = abs(abs(p) / 8.5 + abs(q) / 8 - 1)
        if t < 0.12:
            c = "#8fa0b3"
        if hypot(p, q) < 2.3:
            c = "#d9cba9" if abs(p) + abs(q) > 1.4 else "#8a2f30"
    return 0.45 + 0.55 * z, 1 + i + 128 * j, c, 0
k    = runner()
grain = aniso_noise(scale=(3, 160), octaves=5, gain=0.7, seed=252)
r    = tile_random(k.id, seed=253).value
fuzz = fbm(freq=160, octaves=4, gain=1.0, seed=254)
@pixel(units=128, out="out")
def path(x, y):
    return smoothstep(abs(x - 64 + 5 * noise(x, y, 40, 40, 255)), 34, 6) * (0.6 + 0.5 * noise(x, y, 9, 9, 256))
trod = (path() * worn).clamp()
wool = mix(k.color * (0.62 + 0.18 * k.height + 0.35 * fuzz + 0.15 * r), "#b3a68d", 0.5 * trod)
oak  = mix("#6e4a2c", "#a87b4e", grain)
material(relief=0.008, tile_size=0.7, base=surface(albedo=mix(wool, oak, k.wood), roughness=mix(0.95 - 0.05 * trod, 0.45 + 0.15 * grain, k.wood), height=mix(0.55 + (0.35 * k.height + 0.1 * fuzz) * (1 - 0.5 * trod), 0.05 + 0.04 * grain, k.wood)))
