# Basket smocked velvet, 30 cm across: cloth pinched from behind so that thick folds seem to plait over and under, cushion velvet in moss green
plump = 0.7        # fullness of the folds
@pixel(units=6, out="h_ e id lie")
def knot(x, y):
    p, q = (x + y), (x - y)
    i, j = floor(p / 2), floor(q / 2)
    a, b = p / 2 - i - 0.5, q / 2 - j - 0.5
    s = 1
    if (i + j) % 2 == 1:
        a, b, s = b, a, -1
    w_ = 0.5 - 0.17 * cos(6.2832 * b)
    c = a / w_
    z = 0
    if abs(c) < 1:
        z = sqrt(1 - c * c) * (0.62 + 0.38 * cos(3.1416 * b))
    crease = 0.08 * smoothstep(abs(b), 0.2, 0.5) * sin(30 * a)
    return z + crease * z, smoothstep(z, 0.3, 0.0), 1 + i % 6 + 7 * (j % 6), 0.5 + 0.5 * s * a * 2
p    = knot()
nap  = fbm(freq=128, octaves=4, gain=1.0, seed=591)
tuft = aniso_noise(scale=(200, 110), octaves=3, gain=0.8, seed=414)
soft = fbm(freq=7, octaves=4, gain=0.6, seed=173)
sheen = (0.75 * p.lie + 0.12 * soft + 0.2 * (1 - p.h_)).clamp()
body = mix("#2c3a1c", "#97a65c", sheen.smoothstep(0.2, 0.9)) * (0.62 + 0.3 * tuft + 0.3 * nap) * (1 - 0.7 * p.e)
material(relief=0.05, tile_size=0.3, base=surface(albedo=body, roughness=0.84 - 0.18 * sheen, height=plump * p.h_ + 0.02 * tuft + 0.02 * nap))
