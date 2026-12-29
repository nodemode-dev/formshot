# Yoga mat, 25 cm across: soft lilac foam mat embossed with nested wave lines and tiny closed cells, sweat marks
worn = 0.3         # flattened by use
depth = 0.5        # depth of the relief
@pixel(units=6, out="line_ bar")
def wavy(x, y):
    k = floor(x)
    s = 1 if k % 2 > 0.5 else -1
    f = x - k - 0.5
    v = (y + 0.28 * sin(x * 2.0944)) * 3 + 0
    a = abs(v - floor(v) - 0.5)
    row = floor(v)
    dot = 0.5 + 0.5 * cos(x * 6.2832 * 4 + 3.1416 * row)
    if row % 3 < 0.5:
        return smoothstep(a, 0.36, 0.2) * smoothstep(dot, 0.25, 0.5), 1
    return smoothstep(a, 0.36, 0.2), 0
p    = wavy()
cel  = worley(scale=170, bend=0.3, seed=527)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=536)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=544)
flat = (0.7 * soft + 0.2 * fine - 0.6 + 0.4 * worn).smoothstep(0, 0.2)
cl   = cel.border.smoothstep(0, 0.35)
material(relief=0.008, tile_size=0.25, base=surface(albedo=mix("#7a6aa0", "#b3a4cf", 0.5 * p.line_ + 0.25 * cl + 0.2 * soft) * (1 - 0.12 * flat),
    roughness=0.7 + 0.12 * fine - 0.25 * flat, height=(0.25 + p.line_ * (0.55 - 0.25 * flat) + 0.12 * cl * (1 - 0.5 * flat)) * (0.4 + 1.2 * depth)))
