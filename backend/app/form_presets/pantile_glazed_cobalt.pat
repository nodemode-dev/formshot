# Glazed pantiles, 1.4 m across: S-shaped tiles in deep cobalt, bright on the rolls, glaze pooled dark at the lower lips
@pixel(units=7, out="height id lip")
def pan(x, y):
    i = floor(x)
    v = y * 6 / 7
    j = floor(v)
    f = v - j
    w = 0.5 + 0.5 * sin(6.2832 * (x - i) - 0.6)
    e = min(x - i, i + 1 - x)
    return 0.62 * w ** 0.8 + 0.3 * f, 1 + i + 7 * (j % 6), smoothstep(f, 0.93, 0.99)
p    = pan()
pool = 0.6         # dark glaze at the lips
r    = tile_random(p.id, seed=1).value
flow = fbm(freq=14, octaves=6, gain=0.62, seed=2)
pit  = scatter(count=500, size=0.003, scale=(0.3, 1), softness=1, seed=3)
col  = ramp(0.5 * p.height + 0.25 * r + 0.3 * flow, [(0.15, "#122a5e"), (0.45, "#1e4a94"), (0.8, "#4e83c4")])
col  = mix(col, "#0d1a38", p.lip * pool)
material(relief=0.06, tile_size=1.4, base=surface(albedo=mix(col, "#8a5a3c", pit * 0.6), roughness=0.09 + 0.12 * flow + 0.3 * pit, height=p.height + 0.03 * r + 0.01 * flow))
