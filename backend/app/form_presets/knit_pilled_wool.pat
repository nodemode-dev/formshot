# Pilled wool knit, 12 cm across: old jumper covered in little balls of rubbed-up fibre, matted grey-green stockinette with lint
bobbled = 0.6      # how many pills
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=30, out="height id ply")
def knit(x, y):
    h, i, j, p = vee(x + 0.12 * noise(x, y, 4, 4, 5), y * 1.2 + 0.2 * noise(x, y, 5, 5, 6))
    return h, 1 + i % 30 + 30 * (j % 36), p
k    = knit()
r    = tile_random(k.id, seed=117).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=118)
felt = fbm(freq=5, octaves=5, gain=0.6, seed=119).smoothstep(0.35, 0.65)
@pixel(units=30, out="ball who")
def pills(x, y):
    best, me = 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x / 1.5) + m - 1, floor(y / 1.5) + n - 1
            u, v = i % 20, j % 20
            if rnd(u, v, 71) < 0.75 * bobbled:
                s = 0.22 + 0.5 * rnd(u, v, 72) ** 2
                dx, dy = x - 1.5 * (i + rnd(u, v, 73)), y - 1.5 * (j + rnd(u, v, 74))
                q = 1 - (hypot(dx, dy) * (1 + 0.35 * noise(x, y, 0.5, 0.5, 75)) / s) ** 2
                if q > 0 and s * sqrt(q) > best:
                    best, me = s * sqrt(q), 1 + u + 20 * v
    return best, me
b    = pills()
hair = scratches(count=2200, length=(0.01, 0.05), width=0.0008, angle_spread=180, curve=1.0, seed=121)
wool = mix("#5f6d5c", "#8a9683", (0.45 * k.height + 0.3 * fuzz + 0.2 * r).clamp()) * (0.75 + 0.25 * felt + 0.05 * k.ply)
lint = mix("#8d9789", "#c4c8b8", (0.5 * fuzz + 0.5 * tile_random(b.who, seed=122).value).clamp())
on   = b.ball.smoothstep(0.02, 0.12)
material(relief=0.016, tile_size=0.12, base=surface(albedo=mix(mix(wool, "#b5baa9", hair * 0.45), lint * (0.7 + 0.5 * b.ball), on), roughness=0.95 - 0.05 * k.height, height=0.4 * k.height * (1 - 0.45 * felt) + 0.95 * b.ball + 0.1 * fuzz + 0.05 * hair))
