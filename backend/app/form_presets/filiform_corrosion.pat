# Filiform corrosion, 12 cm across: thin worm tracks creeping out from scratches below clear lacquer on aluminium, each with a pale head
growth = 0.55      # number of threads
scar = scratches(count=16, length=(0.12, 0.4), width=0.0035, angle_spread=180, curve=0.15, depth=(0.8, 1), rough=0.2, seed=88)
near = scar.blur(0.03).auto_levels()
@pixel(units=20, out="worm head id")
def form(x, y, n):
    best, hd, me = 0, 0, 0
    for k in range(5):
        for m in range(5):
            i, j = floor(x) + k - 2, floor(y) + m - 2
            c = (i + 20) % 20 + 20 * ((j + 20) % 20)
            if rnd(c, 1, 95) < growth:
                a = 6.2832 * rnd(c, 2, 102)
                dx, dy = x - i - rnd(c, 3, 109), y - j - rnd(c, 4, 116)
                u, v = dx * cos(a) + dy * sin(a), dy * cos(a) - dx * sin(a)
                l = 0.7 + 1.1 * rnd(c, 5, 123)
                v = v - 0.28 * sin(u * (1.6 + 1.6 * rnd(c, 6, 130)) + 6 * rnd(c, 7, 137)) * smoothstep(l - abs(u), 0, 0.5) - 0.05 * sin(u * 9 + c)
                w = 0.085 * (0.7 + 0.6 * rnd(c, 8, 144))
                if abs(u) < l:
                    z = smoothstep(abs(v), w, w * 0.4)
                    if z > best:
                        best, me = z, 1 + c
                q = hypot(u - l, v) / (w * 1.5)
                if q < 1:
                    best, hd, me = max(best, 1 - q * q), 1, 1 + c
    return best, hd, me
m    = form(n=near)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=151)
on   = (m.worm * (near + 0.6 * soft - 0.26).smoothstep(0, 0.08))
r    = tile_random(m.id, seed=158).value
roll = aniso_noise(scale=(220, 5), octaves=3, gain=0.8, seed=165)
white = on.smoothstep(0.25, 0.5).threshold(0.5)
fine = fbm(freq=110, octaves=4, gain=0.95, seed=172)
material(relief=0.006, tile_size=0.12, base=surface(albedo=mix(mix(mix("#b0b4b7", "#dcdfe0", 0.6 * roll + 0.4 * soft), "#8d8f90", scar * 0.8), mix("#8b8273", "#dcd5c6", 0.45 * r + 0.35 * fine + 0.3 * m.head), white), metallic=1 - white, roughness=mix(0.14 + 0.12 * roll, 0.72, white), height=0.4 + 0.45 * on - 0.4 * scar + 0.03 * fine))
