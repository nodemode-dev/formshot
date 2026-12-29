# Safety netting, 30 cm across: orange debris netting with tiny square holes
faded = 0.35       # bleached by the sun
@pixel(units=40, out="h gap")
def net(x, y):
    i, j = floor(x), floor(y)
    a, b = abs(x - i - 0.5), abs(y - j - 0.5)
    s = 1 - 2 * ((i + j) % 2)
    p, q = smoothstep(0.5 - a, 0.28, 0.12) , smoothstep(0.5 - b, 0.28, 0.12)
    return max(p * (0.7 + 0.2 * s), q * (0.7 - 0.2 * s)), max(p, q) < 0.4
m    = net()
soft = fbm(freq=4, octaves=7, gain=0.64, seed=1)
fine = fbm(freq=128, octaves=3, gain=0.9, seed=2)
fold = fbm(freq=3, octaves=4, gain=0.5, seed=3)
col  = mix(mix("#c25a22", "#d9722f", 0.6 * m.h + 0.4 * fine), "#dba27a", soft.smoothstep(0.4, 0.7) * faded)
material(relief=0.02, tile_size=0.3, base=surface(albedo=col, roughness=0.55 + 0.1 * fine, height=0.7 * fold + 0.12 * m.h, opacity=1 - m.gap))
