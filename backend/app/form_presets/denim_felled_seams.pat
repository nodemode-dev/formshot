# Jeans with felled seams, 26 cm across: flat double seams with two rows of copper-orange stitches, puckered and rubbed pale along the ridges
rubbed = 0.35      # pale ridges on the seams
@pixel(units=192, out="height across id")
def twill_(x, y):
    i, j = floor(x), floor(y)
    k = (i + j) % 3
    a, b = x - i - 0.5, y - j - 0.5
    if k == 0:
        return (0.35 + 0.3 * (1 - 4 * b * b)) * (1 - 2 * a * a), 1, 192 + 1 + j
    return (1 - 2.6 * a * a) * (0.8 + 0.2 * (k == 1)), 0, 1 + i
w    = twill_()
yarn_ = mix(aniso_noise(scale=(520, 40), octaves=3, gain=0.9, seed=792), aniso_noise(scale=(60, 520), octaves=2, gain=0.9, seed=438), w.across)
soft = fbm(freq=4, octaves=7, gain=0.64, seed=109)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=795)
r    = tile_random(w.id, seed=661).value
blue = mix("#284478", "#527ab6", yarn_.smoothstep(0.2, 0.8)) * (0.86 + 0.28 * r)
white = mix("#aeaca2", "#ecebe4", yarn_)
cloth = mix(blue, white, w.across * 0.55) * (0.7 + 0.36 * w.height)
s    = sewn_seam(count=2, at=0.25, direction="down", kind="felled", width=0.05, rows=2, stitch=0.018, thread=0.0062, pucker=0.75, rough=0.4, seed=601)
q    = tile_random(s.id, seed=602).value
puck = aniso_noise(scale=(4, 30), octaves=2, gain=0.5, seed=603)
near = s.band.blur(0.008)
rope = (near * puck.smoothstep(0.45, 0.7) * 1.3).clamp()
body = mix(mix(cloth, white, (0.12 * q + 0.8 * rubbed * rope + 0.12 * soft).clamp()), "#1b2438", s.line * 0.6)
body = mix(body, mix("#a85f22", "#dc9444", fine), s.thread)
material(relief=0.012, tile_size=0.26, base=surface(albedo=body * (0.86 + 0.28 * fine), roughness=0.78 + 0.14 * yarn_, height=0.1 * w.height * (1 - s.thread) + 0.75 * s.height + 0.12 * near * puck + 0.06 * soft))
