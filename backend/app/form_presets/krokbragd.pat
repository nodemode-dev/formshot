# Krokbragd, 16 cm across: upright rows of small hooks, hearts and arrows packed so tight that only the wool weft shows, red, black, gold and white
fluff = 0.5       # soft fibres over the threads
pal = ["#a8322c", "#2b2a2e", "#d59c33", "#ece4d2", "#3d5a78"]
rows = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 3, 3, 3, 3, 3, 3, 3, 0, 3, 0, 0, 0, 0, 3, 0, 3, 3, 3, 3, 3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 1, 2, 2, 2, 2, 1, 2, 1, 2, 1, 2, 2, 2, 2, 2, 2, 2, 3, 2, 3, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 4, 3, 4, 4, 4, 4, 3, 4, 3, 4, 3, 4, 4, 4, 3, 3, 3, 3, 3, 3, 1, 1, 1, 1, 1, 1, 0, 1, 1, 0, 0, 1, 0, 0, 0, 2, 0, 0, 2, 2, 0, 2, 2, 2, 0, 2, 2, 0, 0, 2, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 3, 1, 3, 1, 3, 3, 1, 1, 3, 1, 3, 1, 3, 3, 3, 2, 2, 2, 2, 2, 2, 2, 2, 0, 2, 0, 2, 0, 0, 0, 0, 4, 0, 4, 4, 4, 4, 0, 4, 0, 4, 0, 0, 0, 0, 2, 0, 2, 2, 2, 0, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 3, 1, 3, 1, 3, 3, 3, 3, 3, 1, 3, 1, 3, 1, 1, 1, 1]
@pixel(units=36, out="color height id side twist open")
def cloth(x, y):
    i = floor(x)
    k = 2 - abs(i % 4 - 2)
    v = y * 2 + 0.5 * (k % 2)
    j = floor(v)
    a, b = x - i - 0.5, v - j - 0.5
    c = rows[(j % 72) * 3 + k]
    t = sqrt(max(1 - (b / 0.54) ** 2, 0)) * (0.35 + 0.65 * sqrt(max(1 - (a / 0.56) ** 2, 0)))
    return pal[c], t, 1 + j % 72 + 100 * i, 1, 0.5 + 0.5 * sin(6.2832 * (x * 2 + b)), 1
w    = cloth()
fib  = mix(aniso_noise(scale=(180, 30), octaves=3, gain=0.8, seed=126), aniso_noise(scale=(30, 180), octaves=3, gain=0.8, seed=576), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=523)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=627)
r    = tile_random(w.id, seed=861).value
body = w.color * (0.45 + 0.42 * w.height + 0.22 * fib + 0.12 * w.twist + 0.16 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.009, tile_size=0.16, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
