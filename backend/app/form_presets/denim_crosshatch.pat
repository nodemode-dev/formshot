# Crosshatch denim, 14 cm across: thick and thin yarns both ways that leave a net of pale and dark dashes, deep blue
slubs = 0.6        # contrast of the thick yarns
@pixel(units=192, out="height across id")
def twill_(x, y):
    i, j = floor(x), floor(y)
    k = (i + j) % 3
    a, b = x - i - 0.5, y - j - 0.5
    if k == 0:
        return (0.35 + 0.3 * (1 - 4 * b * b)) * (1 - 2 * a * a), 1, 192 + 1 + j
    return (1 - 2.6 * a * a) * (0.8 + 0.2 * (k == 1)), 0, 1 + i
w    = twill_()
yarn_ = mix(aniso_noise(scale=(520, 40), octaves=3, gain=0.9, seed=475), aniso_noise(scale=(60, 520), octaves=2, gain=0.9, seed=417), w.across)
soft = fbm(freq=4, octaves=7, gain=0.64, seed=400)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=611)
r    = tile_random(w.id, seed=198).value
blue = mix("#22386a", "#4a6aa6", yarn_.smoothstep(0.2, 0.8)) * (0.86 + 0.28 * r)
white = mix("#aeaca2", "#ecebe4", yarn_)
cloth = mix(blue, white, w.across * 0.55) * (0.7 + 0.36 * w.height)
sx   = aniso_noise(scale=(105, 9), octaves=2, gain=0.6, seed=531).smoothstep(0.56, 0.8)
sy   = aniso_noise(scale=(9, 100), octaves=2, gain=0.6, seed=532).smoothstep(0.56, 0.8)
body = mix(cloth, white, (slubs * (0.5 * sx + 0.65 * sy + 0.1 * soft)).clamp()) * (1 - 0.35 * aniso_noise(scale=(105, 7), octaves=2, seed=533).smoothstep(0.55, 0.8))
material(relief=0.004, tile_size=0.14, base=surface(albedo=body * (0.86 + 0.28 * fine), roughness=0.78 + 0.14 * yarn_, height=0.55 * w.height + 0.25 * max(sx, sy) + 0.08 * fine))
