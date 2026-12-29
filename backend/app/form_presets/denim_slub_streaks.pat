# Slub denim, 30 cm across: long uneven upright streaks from hand-spun warp yarns, near-black indigo with a green cast
streaks = 0.65     # strength of the streaks
@pixel(units=192, out="height across id")
def twill_(x, y):
    i, j = floor(x), floor(y)
    k = (i + j) % 4
    a, b = x - i - 0.5, y - j - 0.5
    if k == 0:
        return (0.35 + 0.3 * (1 - 4 * b * b)) * (1 - 2 * a * a), 1, 192 + 1 + j
    return (1 - 2.6 * a * a) * (0.8 + 0.2 * (k == 1)), 0, 1 + i
w    = twill_()
yarn_ = mix(aniso_noise(scale=(520, 40), octaves=3, gain=0.9, seed=669), aniso_noise(scale=(60, 520), octaves=2, gain=0.9, seed=482), w.across)
soft = fbm(freq=4, octaves=7, gain=0.64, seed=424)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=174)
r    = tile_random(w.id, seed=804).value
blue = mix("#1e2f3e", "#3b6076", yarn_.smoothstep(0.2, 0.8)) * (0.86 + 0.28 * r)
white = mix("#aeaca2", "#ecebe4", yarn_)
cloth = mix(blue, white, w.across * 0.55) * (0.7 + 0.36 * w.height)
st   = aniso_noise(scale=(180, 3), octaves=3, gain=0.75, seed=541)
big  = aniso_noise(scale=(46, 2), octaves=2, gain=0.6, seed=542)
line_ = (0.6 * st + 0.4 * big).smoothstep(0.42, 0.68)
body = mix(cloth * 0.8, mix(cloth, white, 0.42), line_ * streaks) * (0.92 + 0.16 * soft)
material(relief=0.003, tile_size=0.3, base=surface(albedo=body * (0.86 + 0.28 * fine), roughness=0.78 + 0.14 * yarn_, height=0.6 * w.height + 0.3 * line_ + 0.08 * fine))
