# Wet otter fur, 20 cm across: soaked brown fur drawn into shining points with dark gaps between
wet = 0.7          # how wet it shines
@pixel(units=22, out="height id t s")
def locks(x, y):
    best, me, tt, ss = 0, 0, 0, 0
    for k in range(3):
        for g in range(5):
            i, j = floor(x) + g - 2, floor(y / 2.2) - k
            u, v = i % 22, j % 10
            t = (y / 2.2 - j - rnd(u, v, 221)) / 1.9
            if t > 0 and t < 1:
                c = x - i - rnd(u, v, 222) - 0.35 * (2 * rnd(u, v, 223) - 1) * t * t
                w = 0.45 * (1 - t) ** 1.15 * smoothstep(t, -0.1, 0.2)
                if abs(c) < w:
                    z = 0.15 + 0.45 * t + 0.2 * sqrt(1 - (c / w) ** 2) + 0.2 * rnd(u, v, 224)
                    if z > best:
                        best, me, tt, ss = z, 1 + u + 22 * v, t, c
    return best, me, tt, 0.5 + 0.5 * noise(ss, tt * 2, 0.18, 0.9, me % 97 + 221)

f    = locks()
r    = tile_random(f.id, seed=231).value
fine = aniso_noise(scale=(250, 14), octaves=3, gain=0.7, seed=232)
gap  = f.height.smoothstep(0.35, 0.05)
col  = mix("#4a3524", "#8a6748", 0.45 * f.t + 0.3 * f.s + 0.25 * r) * (0.75 + 0.4 * fine)
col  = mix(col, "#2a201a", gap * 0.85)
beads = scatter(count=60, size=0.006, scale=(0.4, 1), outline="natural", rough=0.1, softness=1, seed=233).height * f.height.smoothstep(0.4, 0.6)
material(relief=0.06, tile_size=0.2, base=surface(albedo=mix(col, "#a08b76", beads * 0.4), roughness=(0.62 - 0.45 * wet + 0.2 * gap + 0.15 * fine).clamp(0.08, 1), height=0.85 * f.height + 0.06 * fine + 0.06 * beads))
