# Bearing balls, 6 cm across: mirror-bright steel balls rolled together in a tray, one row knocked out of line, thin oil below
gap_ = 0.12        # balls missing from the tray
@pixel(units=7, out="height id")
def form(x, y):
    best, me = 0, 0
    q = 7 / 8
    for k in range(3):
        j = floor(y / q) + k - 1
        o = 0.5 * (abs(j) % 2) 
        for n in range(3):
            i = floor(x - o) + n - 1
            c = (i + 7) % 7 + 7 * ((j + 8) % 8)
            if rnd(c, 1, 660) > gap_:
                R = 0.495
                r = hypot(x - i - o - 0.5 - 0.02 * (rnd(c, 2, 667) - 0.5), y - (j + 0.5) * q - 0.02 * (rnd(c, 3, 674) - 0.5)) / R
                if r < 1:
                    z = 0.05 + R * (1 + sqrt(1 - r * r)) 
                    if z > best:
                        best, me = z, 1 + c
    return best, me
m    = form()
r    = tile_random(m.id, seed=681).value
on   = m.height.threshold(0.05)
hair = scratches(count=300, length=(0.01, 0.05), width=0.0006, angle_spread=180, curve=0.5, seed=688)
fine = fbm(freq=70, octaves=4, gain=0.8, seed=695)
soft = fbm(freq=6, octaves=7, gain=0.64, seed=702)
material(relief=0.1, tile_size=0.06, base=surface(albedo=mix(mix("#34404a", "#4c5a66", soft), mix("#c6c9cb", "#eceded", 0.5 * r + 0.5 * soft), on), metallic=on, roughness=mix(0.14 + 0.3 * soft, 0.03 + 0.05 * r + 0.12 * hair + 0.03 * fine, on), height=m.height))
