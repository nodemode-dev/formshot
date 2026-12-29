# Salmon, 15 cm across: orange muscle in chevrons parted by white fat lines, wet and slightly fibrous
fat  = 0.5         # width of the fat lines
@pixel(units=6, out="band id")
def flakes(x, y):
    a = abs(x - 3) - 0.0
    v = y + 0.85 * a - 0.12 * a * a + 0.09 * noise(x, y, 1.5, 1.0, 2)
    j = floor(v)
    f = v - j
    return min(f, 1 - f), 1 + (j + 12) % 6
s    = flakes()
r    = tile_random(s.id, seed=1).value
fib  = warp(aniso_noise(scale=(14, 150), octaves=4, gain=0.65, seed=3), amount=0.02, freq=5, octaves=3, seed=4)
soft = fbm(freq=6, octaves=6, gain=0.6, seed=5)
line = s.band.smoothstep(0.03 + 0.1 * fat, 0.02)
mid  = (0.03 - abs(tiles(count=(1, 1), gap=0, bevel=0, align="edge").uv.x - 0.5)).smoothstep(0, 0.03)
meat = mix("#d9562f", "#f59a6c", 0.4 * fib + 0.3 * soft + 0.2 * r + 0.1)
col  = mix(meat, "#f8dcc6", max(line, mid * 0.6) * 0.85)
material(relief=0.014, tile_size=0.15, base=surface(albedo=col, roughness=0.12 + 0.12 * fib, height=0.5 * s.band.smoothstep(0, 0.3) + 0.2 * soft + 0.08 * fib))
