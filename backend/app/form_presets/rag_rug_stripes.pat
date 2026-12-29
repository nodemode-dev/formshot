# Rag rug, 50 cm across: torn cotton strips woven in bands of faded blue, red, white and floral scraps, bundled edges and thin white warp
frayed = 0.4       # torn threads at the strips
tone = ["#5d7f9e", "#e4ddcf", "#b34a45", "#2f3f5c", "#d9b35c", "#8fa7a0", "#e4ddcf", "#c98a80", "#6d6a72", "#a9bccb", "#7a3b4c", "#e4ddcf"]
@pixel(units=30, out="height id color warp_")
def strips(x, y):
    w = y + 0.16 * noise(x, y, 3, 0.8, 311)
    j = floor(w)
    b = w - j - 0.5
    who = j % 30
    cut_ = floor(rnd(who, 1, 312) * 30)
    piece = 1 if (x - cut_) % 30 < 14 else 0
    c = tone[floor(rnd(floor(who / 2), 3 + piece * rnd(who, 4, 319), 313) * 11.99)]
    i = floor(x / 1.5)
    t = x / 1.5 - i - 0.5
    over = 0.5 + 0.5 * cos(6.2832 * (x / 3 + 0.5 * (j % 2)))
    crease = fbm(x, y, 2.2, 0.35, 314 + who, 4, 0.7)
    z = sqrt(max(1 - (b / 0.54) ** 2, 0)) * (0.55 + 0.35 * over) + 0.16 * crease
    if rnd(who, 6, 315) > 0.72 and noise(x, y, 0.55, 0.42, 316) > 0.42:
        c = mix(c, "#f0e9dc", 0.75)
    d = abs(t) / 0.1
    if d < 1 and over < 0.45:
        return 0.55 + 0.2 * sqrt(1 - d * d), 2000 + i % 20 + 20 * who, "#e8e2d4", 1
    return z, 1 + who + 40 * piece, c, 0
k    = strips()
r    = tile_random(k.id, seed=317).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=318)
thr  = aniso_noise(scale=(30, 240), octaves=3, gain=0.8, seed=320)
hair = scratches(count=700, length=(0.015, 0.05), width=0.0009, angle_spread=40, curve=0.8, seed=321)
col  = k.color * (0.4 + 0.5 * k.height + 0.2 * fuzz + 0.2 * thr + 0.12 * r)
material(relief=0.024, tile_size=0.5, base=surface(albedo=mix(col, "#e9e3d6", hair * frayed * 0.7), roughness=0.92, height=0.9 * k.height + 0.04 * thr + 0.04 * fuzz + 0.03 * hair))
