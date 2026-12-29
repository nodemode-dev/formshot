# Stonewashed denim, 50 cm across: mid blue cotton tumbled with pumice, pale cloudy patches, rubbed specks and soft wrinkles
washed = 0.6       # how far the blue has gone
@pixel(units=192, out="height across id")
def twill_(x, y):
    i, j = floor(x), floor(y)
    k = (i + j) % 3
    a, b = x - i - 0.5, y - j - 0.5
    if k == 0:
        return (0.35 + 0.3 * (1 - 4 * b * b)) * (1 - 2 * a * a), 1, 192 + 1 + j
    return (1 - 2.6 * a * a) * (0.8 + 0.2 * (k == 1)), 0, 1 + i
w    = twill_()
yarn_ = mix(aniso_noise(scale=(520, 40), octaves=3, gain=0.9, seed=727), aniso_noise(scale=(60, 520), octaves=2, gain=0.9, seed=155), w.across)
soft = fbm(freq=3, octaves=7, gain=0.64, seed=321)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=161)
r    = tile_random(w.id, seed=142).value
blue = mix("#2f4d80", "#6b90c0", yarn_.smoothstep(0.2, 0.8)) * (0.86 + 0.28 * r)
white = mix("#aeaca2", "#ecebe4", yarn_)
cloth = mix(blue, white, w.across * 0.55) * (0.7 + 0.36 * w.height)
f    = folded(count=(4, 3), fold=0.0, rumple=0.6, crumple=0.55, stiff=0.35, uneven=0.7, seed=521)
speck = fbm(freq=70, octaves=4, gain=0.8, mode="ridged", seed=522).smoothstep(0.62, 0.85)
rub  = (soft.smoothstep(0.35, 0.8) * 0.55 + f.crease * 0.45 + speck * 0.35).clamp() * washed
body = mix(cloth, white * 0.92, rub)
material(relief=0.02, tile_size=0.5, base=surface(albedo=body * (0.86 + 0.28 * fine), roughness=0.78 + 0.14 * yarn_, height=0.85 * f.height + 0.03 * w.height + 0.02 * fine))
