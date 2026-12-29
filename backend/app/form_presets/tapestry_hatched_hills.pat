# Tapestry weave, 40 cm across: rolling fields of colour beaten in tight weft, the shades meet in combed hatching, ochre, moss, rust, dusk blue and cream
fluff = 0.45       # soft fibres over the threads
pal = ["#c4913c", "#6d7a45", "#a6502f", "#4a5f7c", "#e6d7b8", "#33404a"]
@pixel(units=96, out="color height id side twist open")
def cloth(x, y):
    i = floor(x / 2)
    v = y * 1.5 + 0.5 * (i % 2)
    j = floor(v)
    a, b = x / 2 - i - 0.5, v - j - 0.5
    comb = 3.4 * (abs(j % 6 - 3) - 1.5)
    k = 0
    for n in range(6):
        line_ = 16 * n + 9 * sin(6.2832 * (x + comb) / 96 + 2.1 * n) + 4 * sin(12.5664 * (x + comb) / 96 + 1.3 * n * n)
        d = y - line_
        d = d - 96 * floor(d / 96)
        if d < 24 - 6 * (n % 2):
            k = n
    t = sqrt(max(1 - (b / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - (a / 0.58) ** 2, 0)))
    return pal[k], t, 1 + j % 144 + 150 * k, 1, 0.5 + 0.5 * sin(6.2832 * (x + b)), 1
w    = cloth()
fib  = mix(aniso_noise(scale=(480, 30), octaves=3, gain=0.8, seed=272), aniso_noise(scale=(30, 480), octaves=3, gain=0.8, seed=264), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=814)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=334)
r    = tile_random(w.id, seed=825).value
body = w.color * (0.5 + 0.38 * w.height + 0.22 * fib + 0.08 * w.twist + 0.2 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.006, tile_size=0.4, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
