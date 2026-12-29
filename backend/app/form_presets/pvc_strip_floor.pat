# Woven vinyl floor, 30 cm across: flat glossy strands, sand and grey
dust = 0.3         # dust and scuffs
@pixel(units=48, out="h")
def form(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    if (i + j) % 2 > 0.5:
        a, b = b, a
    return smoothstep(0.47 - abs(a), 0, 0.12) * (0.6 + 0.4 * cos(3.1416 * b))
f    = form()
soft = fbm(freq=5, octaves=8, gain=0.66, seed=1)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=2)
scuf = scratches(count=300, length=(0.01, 0.08), width=0.0009, angle_spread=180, curve=0.3, seed=3)
grey = (soft.smoothstep(0.45, 0.75) * 0.6 + 0.4 * scuf * f) * dust
col  = mix("#8d8574", "#b7ae9a", (0.5 * f + 0.3 * soft + 0.2 * fine).clamp())
material(relief=0.004, tile_size=0.3, base=surface(albedo=mix(col, "#a39d92", grey * 0.6), roughness=(0.4 + 0.12 * fine + 0.2 * grey).clamp(), height=0.92 * f + 0.02 * fine))
