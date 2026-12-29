# Frayed denim rows, 40 cm across: overlapping strips of jeans with combed out white fringes hanging over the next one
ravel = 0.5        # how far the edges ravel
@pixel(units=192, out="height across id")
def twill_(x, y):
    i, j = floor(x), floor(y)
    k = (i + j) % 3
    a, b = x - i - 0.5, y - j - 0.5
    if k == 0:
        return (0.35 + 0.3 * (1 - 4 * b * b)) * (1 - 2 * a * a), 1, 192 + 1 + j
    return (1 - 2.6 * a * a) * (0.8 + 0.2 * (k == 1)), 0, 1 + i
w    = twill_()
yarn_ = mix(aniso_noise(scale=(520, 40), octaves=3, gain=0.9, seed=447), aniso_noise(scale=(60, 520), octaves=2, gain=0.9, seed=259), w.across)
soft = fbm(freq=4, octaves=7, gain=0.64, seed=616)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=638)
r    = tile_random(w.id, seed=642).value
blue = mix("#2c4a82", "#5f88c2", yarn_.smoothstep(0.2, 0.8)) * (0.86 + 0.28 * r)
white = mix("#aeaca2", "#ecebe4", yarn_)
cloth = mix(blue, white, w.across * 0.55) * (0.7 + 0.36 * w.height)
@pixel(units=6, out="d id fringe up")
def strip(x, y):
    j = floor(y)
    f = y - j
    jj = j % 6
    lim = 0.52 + 0.03 * noise(x, y, 1.2, 1, 71 + jj)
    i = floor((x + 0.06 * noise(x, y, 0.7, 0.5, 72)) * 26)
    len_ = 0.72 + 0.24 * rnd(i % 156, jj, 73)
    g = 0
    if f > lim and f < len_:
        k = (x + 0.06 * noise(x, y, 0.7, 0.5, 72)) * 26 - i - 0.5
        g = sqrt(max(1 - (k / 0.42) ** 2, 0)) * smoothstep(f, len_, len_ - 0.05)
    return f - lim, 1 + jj, g, f
p    = strip()
q    = tile_random(p.id, seed=621).value
on   = 1 - p.d.smoothstep(0, 0.01)
base_ = mix(cloth, white, 0.4 * q * q + 0.12 * soft)
fr   = mix(mix("#8f9bb0", "#dfe0de", fine), "#f0eee6", p.fringe * 0.5)
body = mix(base_ * (0.62 + 0.38 * on), fr, p.fringe.smoothstep(0.1, 0.5) * (1 - on))
body = mix(body, white, on * p.d.smoothstep(-0.07 - 0.1 * ravel, 0) * 0.75)
material(relief=0.02, tile_size=0.4, base=surface(albedo=body * (0.86 + 0.28 * fine), roughness=0.78 + 0.14 * yarn_, height=mix(0.15 * p.up, 0.5 + 0.2 * p.up, on) + 0.35 * p.fringe * (1 - on) + 0.06 * w.height))
