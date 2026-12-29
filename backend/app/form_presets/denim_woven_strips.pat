# Woven jeans strips, 50 cm across: strips cut from old jeans plaited over and under, each another blue with fuzzy cut edges
ravel = 0.4        # fuzz on the cut edges
@pixel(units=192, out="height across id")
def twill_(x, y):
    i, j = floor(x), floor(y)
    k = (i + j) % 3
    a, b = x - i - 0.5, y - j - 0.5
    if k == 0:
        return (0.35 + 0.3 * (1 - 4 * b * b)) * (1 - 2 * a * a), 1, 192 + 1 + j
    return (1 - 2.6 * a * a) * (0.8 + 0.2 * (k == 1)), 0, 1 + i
w    = twill_()
yarn_ = mix(aniso_noise(scale=(520, 40), octaves=3, gain=0.9, seed=268), aniso_noise(scale=(60, 520), octaves=2, gain=0.9, seed=799), w.across)
soft = fbm(freq=4, octaves=7, gain=0.64, seed=484)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=732)
r    = tile_random(w.id, seed=873).value
blue = mix("#233d70", "#527cb8", yarn_.smoothstep(0.2, 0.8)) * (0.86 + 0.28 * r)
white = mix("#aeaca2", "#ecebe4", yarn_)
cloth = mix(blue, white, w.across * 0.55) * (0.7 + 0.36 * w.height)
@pixel(units=8, out="t id e")
def mat(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    me = 1 + i
    if (i + j) % 2 == 1:
        a, b, me = b, a, 20 + j
    e = 0.46 - abs(a) + 0.02 * noise(x, y, 0.15, 0.15, 74)
    return smoothstep(e, 0, 0.04) * (0.55 + 0.45 * cos(3.1416 * b)), me, e
p    = mat()
q    = tile_random(p.id, seed=631).value
edge = (1 - p.e.smoothstep(0, 0.02 + 0.08 * ravel))
body = mix(cloth, white, (q * q * 0.95 + 0.2 * (soft - 0.4)).clamp())
body = mix(body, white, edge * 0.7) * (0.35 + 0.65 * p.t.smoothstep(0, 0.4))
material(relief=0.02, tile_size=0.5, base=surface(albedo=body * (0.86 + 0.28 * fine), roughness=0.78 + 0.14 * yarn_, height=0.85 * p.t + 0.06 * w.height + 0.03 * fine))
