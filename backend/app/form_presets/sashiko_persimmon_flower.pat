# One-stitch sashiko, 20 cm across: stepped flowers built only from short upright and level stitches on a grid, red thread on natural linen
fade = 0.4         # washed-out patches
rowx = [0, 1, 1, 0, 1, 0, 0, 1, 0, 0]
@pixel(units=20, out="thread along")
def stitches(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    ny, nx = floor(y + 0.5), floor(x + 0.5)
    v, u = y - ny, x - nx
    h1 = ((i + rowx[ny % 10]) % 2 == 0) * smoothstep(abs(a), 0.44, 0.36) * sqrt(max(1 - (v / 0.12) ** 2, 0))
    h2 = ((j + rowx[nx % 10]) % 2 == 0) * smoothstep(abs(b), 0.44, 0.36) * sqrt(max(1 - (u / 0.12) ** 2, 0))
    if h1 > h2:
        return h1, x
    return h2, y
s    = stitches()
w    = fbm(freq=128, octaves=4, gain=1.0, seed=410)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=721)
gx, gy = aniso_noise(scale=(200, 40), octaves=2, gain=0.8, seed=761), aniso_noise(scale=(40, 200), octaves=2, gain=0.8, seed=657)
plain = mix("#cdbd9c", "#e4d8bc", gx) * (0.92 + 0.16 * soft * fade)
dip  = s.thread.blur(0.007)
yarn = mix("#9c2a2c", "#cf4a44", (0.45 * w + 0.55 * (0.5 + 0.5 * sin(6.2832 * s.along * 3))).clamp())
body = mix(plain * (0.7 + 0.3 * gx + 0.3 * gy) * (1 - 0.35 * dip * (1 - s.thread)), yarn, s.thread.smoothstep(0.05, 0.4))
material(relief=0.005, tile_size=0.2, base=surface(albedo=body, roughness=0.86 - 0.1 * s.thread, height=0.4 + 0.12 * (gx + gy) * 0.5 + 0.12 * soft - 0.35 * dip + 0.55 * s.thread))
