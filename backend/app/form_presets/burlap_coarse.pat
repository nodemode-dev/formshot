# Coarse burlap, 10 cm across: hairy jute threads, thick and thin, that leave uneven holes, straw brown sacking
fluff = 0.55       # soft fibres over the threads
pal = ["#a98455", "#bd9a68"]
@pixel(units=24, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x + 0.35 * noise(x, y, 3, 8, 811)), floor(y + 0.35 * noise(x, y, 8, 3, 812))
    a, b = x + 0.35 * noise(x, y, 3, 8, 811) - i - 0.5, y + 0.35 * noise(x, y, 8, 3, 812) - j - 0.5
    i, j = i % 24, j % 24
    wa = 0.32 + 0.14 * noise(i * 5.3 % 24, y, 1, 3, 813) + 0.08 * (rnd(i, 1, 814) - 0.5)
    wb = 0.34 + 0.16 * noise(x, j * 5.3 % 24, 3, 1, 815) + 0.08 * (rnd(j, 2, 814) - 0.5)
    up = (i + j) % 2
    ta = sqrt(max(1 - (a / wa) ** 2, 0)) * (0.62 + 0.38 * up * cos(3.1416 * b))
    tb = sqrt(max(1 - (b / wb) ** 2, 0)) * (0.62 + 0.38 * (1 - up) * cos(3.1416 * a))
    if tb > ta:
        return pal[1], tb, 40 + j, 1, 0.5 + 0.5 * sin(6.2832 * (x * 1.0 + b * 1.4)), 1
    return pal[0], ta, 1 + i, 0, 0.5 + 0.5 * sin(6.2832 * (y * 1.0 + a * 1.4)), ta > 0
w    = cloth()
fib  = mix(aniso_noise(scale=(120, 30), octaves=3, gain=0.8, seed=271), aniso_noise(scale=(30, 120), octaves=3, gain=0.8, seed=484), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=842)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=447)
r    = tile_random(w.id, seed=179).value
hair = scratches(count=900, length=(0.02, 0.07), width=0.0014, angle_spread=360, curve=1.0, seed=816)
body = w.color * (0.35 + 0.4 * w.height + 0.4 * fib + 0.2 * w.twist + 0.2 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix("#4a3a28", body, w.open)
body = mix(body, "#cdb083", hair * 0.55)
material(relief=0.014, tile_size=0.1, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.9 - 0.3 * fluff) * w.height + 0.05 * w.twist * w.open + 0.25 * fluff * fuzz + 0.12 * hair, opacity=w.open))
