# Tatami, 60 cm across: fine rush over straw core, tight ribs, some stalks still green, a dark cloth-worn sheen
fresh = 0.35       # share of green rush
@pixel(units=90, out="height id")
def rush(x, y):
    i, j = floor(x / 3), floor(y)
    a, b = x / 3 - i, y - j
    k = (i + j) % 2
    h = sqrt(max(1 - ((b - 0.5) / 0.55) ** 2, 0))
    d = abs(a - 0.5) * 2
    return h * (0.55 + 0.45 * sqrt(max(1 - d * d, 0)) * (0.6 + 0.4 * k)) , 1 + j
t    = rush()
r, s = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
fib  = aniso_noise(scale=(18, 256), octaves=3, gain=0.75, seed=4)
long = aniso_noise(scale=(3, 90), octaves=3, gain=0.6, seed=5)
gold = mix("#a88d52", "#dcc68c", 0.5 * r + 0.5 * fib)
green = mix("#7d8650", "#b3b980", 0.5 * s + 0.5 * fib)
col  = mix(gold, green, (fresh + 0.8 * (long - 0.5)).smoothstep(0.2, 0.6)) * (0.5 + 0.55 * t.height)
material(relief=0.006, tile_size=0.6, base=surface(albedo=col, roughness=0.6 + 0.15 * fib, height=0.9 * t.height + 0.08 * fib))
