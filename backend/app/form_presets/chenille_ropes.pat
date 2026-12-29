# Chenille rope cloth, 10 cm across: fat furry caterpillar yarns side by side that change colour along their length, ochre, cream and rose
plush = 0.6        # length of the fuzz
@pixel(units=9, out="t id tuft tone")
def rope(x, y):
    x = (x + 0.5) % 9
    v = x + 0.12 * noise(x, y, 1.5, 3, 871)
    j = floor(v)
    b = v - j - 0.5
    wd = 0.5 + 0.07 * noise(j * 2.3 % 9, y, 1, 0.25, 874)
    c = b / wd
    f = 0
    for k in range(3):
        q = y * (9 + 3 * k) + 2.2 * abs(b) + 4 * rnd(j % 9, k, 872) + 0.9 * noise(x, y, 0.16, 0.16, 875 + k)
        f = f + 0.5 + 0.5 * cos(6.2832 * q)
    return sqrt(max(1 - c * c, 0)), 1 + j % 9, f / 3, 0.5 + 0.5 * noise(j * 3.1 % 9, y, 1, 1.6, 873) + 0.25 * noise(x, y, 0.3, 0.3, 876)
k    = rope()
fuzz = fbm(freq=100, octaves=5, gain=1.0, seed=330)
soft = aniso_noise(scale=(18, 60), octaves=4, gain=0.8, seed=822)
hair = scratches(count=4000, length=(0.012, 0.034), width=0.0014, angle_spread=360, curve=1.0, seed=885)
col  = ramp(k.tone.clamp(), [(0.1, "#a5524f"), (0.35, "#d29a86"), (0.5, "#eadcc0"), (0.7, "#c89440"), (0.95, "#8b6a34")])
body = col * (0.36 + 0.34 * k.t + 0.2 * k.tuft + 0.34 * fuzz + 0.16 * soft)
body = mix(body, body * 0.55 + "#efe6d4" * 0.45, hair * plush * 0.7)
material(relief=0.016, tile_size=0.1, base=surface(albedo=body, roughness=0.94, height=(0.62 - 0.15 * plush) * k.t + 0.12 * k.tuft * k.t + 0.4 * plush * fuzz * (0.3 + 0.7 * k.t) + 0.16 * hair))
