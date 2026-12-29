# Torch-tempered steel, 30 cm across: polished steel touched by a flame in overlapping spots, rings of straw, purple and blue round each one
heat = 0.55        # how hot each spot got
@pixel(units=5, out="t who")
def form(x, y):
    best, me = 0, 0
    for k in range(5):
        for n in range(5):
            i, j = floor(x) + n - 2, floor(y) + k - 2
            c = (i + 5) % 5 + 5 * ((j + 5) % 5)
            r = hypot(x - i - rnd(c, 1, 767), y - j - rnd(c, 2, 774)) + 0.03 * noise(x, y, 0.5, 0.5, 781)
            R = 0.65 + 0.6 * rnd(c, 3, 788)
            z = (1 - smoothstep(r, 0, R)) * (0.7 + 0.3 * rnd(c, 4, 795))
            if z > best:
                best, me = z, 1 + c
    return best, me
m    = form()
hair = aniso_noise(scale=(5, 420), octaves=3, gain=0.8, seed=802)
soft = fbm(freq=20, octaves=5, gain=0.6, seed=809)
v    = (m.t * (0.6 + 0.8 * heat) + 0.03 * (soft - 0.5)).clamp()
tint = ramp(v, [(0.08, "#cfd1d1"), (0.22, "#e2cd96"), (0.33, "#c8996c"), (0.43, "#a578a2"), (0.54, "#7486cf"), (0.68, "#8cb7d8"), (0.82, "#b7c2bb"), (1, "#a8a29b")])
material(relief=0.0008, tile_size=0.3, base=surface(albedo=tint * (0.9 + 0.16 * hair), metallic=1, roughness=0.14 + 0.16 * hair + 0.12 * v, height=0.5 + 0.2 * hair))
