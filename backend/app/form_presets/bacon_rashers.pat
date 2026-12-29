# Streaky bacon, 24 cm across: long rippled rashers side by side, pink meat and white fat in wandering bands, smoked rind
fat  = 0.5         # share of fat
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=6, out="height id v wavy")
def rashers(x, y):
    i0 = floor(y)
    best, me, vv, ww = 0, 0, 0, 0
    for k in range(3):
        i = i0 + k - 1
        m = i % 6
        c = i + 0.5 + 0.06 * sin(x * 1.0472 * 2 + 6 * rnd(m, 1, 711))
        b = y - c
        w = 0.53 + 0.03 * sin(x * 3.1416 + 6 * rnd(m, 2, 719))
        if abs(b) < w:
            wv = 0.5 + 0.5 * sin(x * 6.2832 * (1 + 0 * m) + 1.1 * sin(x * 1.0472 + m) + 7 * rnd(m, 3, 730) + 1.5 * b)
            h = 0.15 + 0.3 * rnd(m, 4, 737) + 0.4 * wv * (0.5 + abs(b)) + 0.1 * smoothstep(w - abs(b), 0, 0.06)
            if h > best:
                best, me, vv, ww = h, 1 + m, b / w, wv
    return best, me, vv, ww
p    = rashers()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=746)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=754)
@pixel(units=6, out="lean")
def bands(x, y):
    v = p.v * 1.9 + 0.55 * noise(x, y, 2.2, 0.7, 765) + 0.16 * noise(x, y, 0.5, 0.2, 772) + 7 * rnd(p.id, 3, 781)
    return 0.5 + 0.5 * sin(v * 3.3) + 0.22 * fbm(x, y, 0.5, 0.12, 789, 4, 0.6)
b    = bands()
lean = (b.lean - 0.12 - 0.62 * fat + 0.12).smoothstep(0, 0.12)
fibre = aniso_noise(scale=(9, 130), octaves=4, gain=0.7, seed=800)
rind = abs(p.v).smoothstep(0.93, 0.97) * (p.v).smoothstep(0, 0.1)
meat = mix("#a63a3a", "#d87a70", 0.6 * fibre + 0.4 * soft)
wfat = mix("#e9cdb8", "#f0e6da", 0.5 * soft + 0.5 * fine)
material(relief=0.035, tile_size=0.24, base=surface(albedo=(mix(mix(wfat, meat, lean), "#8f5524", rind) * (0.75 + 0.3 * p.height)) * (1 - 0.4 * vary * tile_random(p.id, seed=807).value),
    roughness=0.22 + 0.16 * lean + 0.1 * fine, height=(p.height + 0.02 * fibre - 0.03 * lean) * (0.4 + 1.2 * depth)))
