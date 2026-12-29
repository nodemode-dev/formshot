# Selvedge denim, 24 cm across: raw indigo loom edges laid over each other, the white self edge closed with a red thread
shade = 0.5        # shadow under the edge
@pixel(units=192, out="height across id")
def twill_(x, y):
    i, j = floor(x), floor(y)
    k = (i + j) % 3
    a, b = x - i - 0.5, y - j - 0.5
    if k == 0:
        return (0.35 + 0.3 * (1 - 4 * b * b)) * (1 - 2 * a * a), 1, 192 + 1 + j
    return (1 - 2.6 * a * a) * (0.8 + 0.2 * (k == 1)), 0, 1 + i
w    = twill_()
yarn_ = mix(aniso_noise(scale=(520, 40), octaves=3, gain=0.9, seed=820), aniso_noise(scale=(60, 520), octaves=2, gain=0.9, seed=759), w.across)
soft = fbm(freq=5, octaves=7, gain=0.64, seed=443)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=506)
r    = tile_random(w.id, seed=75).value
blue = mix("#1f2c50", "#3e5488", yarn_.smoothstep(0.2, 0.8)) * (0.86 + 0.28 * r)
white = mix("#aeaca2", "#ecebe4", yarn_)
cloth = mix(blue, white, w.across * 0.55) * (0.7 + 0.36 * w.height)
@pixel(units=24, out="band red edge lie")
def lap(x, y):
    p = x % 12
    e = p - 9.6
    wob = 0.05 * noise(x, y, 4, 1.5, 341)
    b = e + wob
    return (b < 0) * smoothstep(b, -1.25, -1.2), smoothstep(abs(b + 0.42), 0.13, 0.09), b, p / 12
e    = lap()
self_ = white * (0.92 + 0.1 * waves(shape="sine", freq=(0, 64)))
body = mix(cloth, self_, e.band)
body = mix(body, mix("#8d2228", "#c0413f", yarn_), e.red * e.band)
body = body * (0.94 + 0.12 * soft)
under = e.edge.smoothstep(0, 0.01)
body = body * (1 - 0.55 * under * (1 - e.edge.smoothstep(0, shade * 1.5 + 0.1)))
material(relief=0.012, tile_size=0.24, base=surface(albedo=body * (0.86 + 0.28 * fine), roughness=0.78 + 0.14 * yarn_, height=0.22 * w.height + 0.05 * fine + 0.5 * (1 - under) * (0.6 + 0.4 * e.lie) + 0.06 * e.band * waves(shape="sine", freq=(0, 64))))
