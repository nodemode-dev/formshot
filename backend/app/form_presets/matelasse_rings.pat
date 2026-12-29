# Matelasse, 45 cm across: cream cotton that looks quilted but is woven so, linked rings and petals swell between fine stitched lines
puff = 0.6         # how padded it looks
@pixel(units=4, out="d")
def rings_(x, y):
    d = 9
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            r = hypot(x - i - 0.5, y - j - 0.5)
            d = min(d, abs(r - 0.7071))
            d = min(d, abs(r - 0.16))
    return d
p    = rings_()
plump = p.d.smoothstep(0, 0.13).pow(0.6)
w1   = waves(shape="sine", freq=(64, 0)) * waves(shape="sine", freq=(0, 64))
pebb = worley(scale=130, jitter=0.4, seed=768)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=876)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=781)
puck = fbm(freq=30, octaves=4, gain=0.6, seed=220)
body = mix("#b8ab90", "#ece2cc", (0.62 * plump + 0.18 * w1 + 0.2 * fine).clamp()) * (0.94 + 0.1 * soft)
material(relief=0.013, tile_size=0.45, base=surface(albedo=body, roughness=0.84 + 0.08 * fine, height=puff * plump + 0.1 * puck * (1 - plump * 0.5) + 0.06 * w1 + 0.04 * (1 - pebb.f1) + 0.03 * fine))
