# Acid wash denim, 60 cm across: sharp marbled patches of white over bright blue where bleach soaked stones touched the cloth
bleach = 0.5       # share of white
@pixel(units=192, out="height across id")
def twill_(x, y):
    i, j = floor(x), floor(y)
    k = (i + j) % 3
    a, b = x - i - 0.5, y - j - 0.5
    if k == 0:
        return (0.35 + 0.3 * (1 - 4 * b * b)) * (1 - 2 * a * a), 1, 192 + 1 + j
    return (1 - 2.6 * a * a) * (0.8 + 0.2 * (k == 1)), 0, 1 + i
w    = twill_()
yarn_ = mix(aniso_noise(scale=(520, 40), octaves=3, gain=0.9, seed=855), aniso_noise(scale=(60, 520), octaves=2, gain=0.9, seed=601), w.across)
soft = fbm(freq=3, octaves=7, gain=0.64, seed=447)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=397)
r    = tile_random(w.id, seed=502).value
blue = mix("#2a569a", "#5f93d0", yarn_.smoothstep(0.2, 0.8)) * (0.86 + 0.28 * r)
white = mix("#aeaca2", "#ecebe4", yarn_)
cloth = mix(blue, white, w.across * 0.55) * (0.7 + 0.36 * w.height)
bl   = warp(fbm(freq=5, octaves=6, gain=0.6, mode="billow", seed=551), amount=0.05, freq=8, octaves=4, seed=552)
vein = fbm(freq=6, octaves=6, gain=0.62, mode="ridged", seed=553)
out_ = (bl * 1.1 + 0.35 * vein - 0.35 + 0.36 * bleach).smoothstep(0.36, 0.54)
f    = folded(count=(3, 4), fold=0.0, rumple=0.5, crumple=0.3, stiff=0.4, seed=554)
body = mix(cloth, white * 0.97, out_ * (0.75 + 0.25 * yarn_)) * (0.93 + 0.14 * soft)
material(relief=0.018, tile_size=0.6, base=surface(albedo=body * (0.86 + 0.28 * fine), roughness=0.78 + 0.14 * yarn_, height=0.85 * f.height + 0.03 * w.height + 0.02 * fine))
