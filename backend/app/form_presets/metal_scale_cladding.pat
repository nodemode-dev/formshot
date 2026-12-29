# Titanium scales, 1.2 m across: folded diamond plates in warm grey, each catching the light at its own tilt
@pixel(units=6, out="height id lx ly")
def plates(x, y):
    p, q = x + y, x - y
    i, j = floor(p), floor(q)
    a, b = p - i, q - j
    e = min(min(a, 1 - a), min(b, 1 - b))
    down = (a - b + 1) / 2
    u, v = floor((i + j) / 2), i - j
    me = 1 + (i % 12) + 12 * ((j + 12) % 12)
    me = 1 + ((i + j + 24) % 12) + 12 * ((i - j + 24) % 12)
    return 0.15 + 0.6 * down + 0.12 * smoothstep(e, 0.05, 0.0), me, a - 0.5, b - 0.5
s    = plates()
tilt = 0.5         # unevenness of the plates
r, q = tile_random(s.id, seed=1).value, tile_random(s.id, seed=2).value
brush = aniso_noise(scale=(300, 6), octaves=3, gain=0.75, seed=3)
soft = fbm(freq=5, octaves=6, gain=0.62, seed=4)
pill = fbm(freq=9, octaves=2, gain=0.4, seed=5)
col  = ramp(0.6 * r + 0.4 * soft, [(0, "#a39a8e"), (0.5, "#b9b0a4"), (1, "#cfc8bd")])
material(relief=0.018, tile_size=1.2, base=surface(albedo=col, metallic=1, roughness=0.3 + 0.1 * brush + 0.12 * soft, height=s.height + tilt * 0.25 * (s.lx * (r - 0.5) + s.ly * (q - 0.5)) + 0.1 * pill))
