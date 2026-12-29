# Strawberry, 5 cm across: glossy red skin, yellow seeds each sunk in its own dimple, paler toward the shoulders
ripe = 0.7         # 0 = pale, 1 = dark red
@pixel(units=9, out="dent seed id")
def berries(x, y):
    best, me, sd = 9, 0, 0
    h = 1.125
    for k in range(3):
        j = floor(y / h) + k - 1
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off)
        for q in range(3):
            c = i + q - 1
            u, v = (c + 9) % 9, (j + 8) % 8
            px = x - (c + off + 0.5) - 0.16 * (rnd(u, v, 1) - 0.5)
            py = y - (j + 0.5) * h - 0.16 * (rnd(u, v, 2) - 0.5)
            r = hypot(px, py * 0.85)
            if r < best:
                best, me = r, 1 + u + 9 * v
                t = clamp((py + 0.16) / 0.32, 0, 1)
                sd = smoothstep(hypot(px / (0.085 * (0.35 + 0.65 * t)), py / 0.16), 1.05, 0.85)
    return smoothstep(best, 0.36, 0.05), sd, me
b    = berries()
r    = tile_random(b.id, seed=3).value
soft = fbm(freq=4, octaves=6, gain=0.6, seed=4)
hair = fbm(freq=60, octaves=4, gain=0.7, seed=5)
skin = ramp(0.55 * soft + 0.3 * (1 - b.dent) + 0.2 * hair + 0.5 * (0.7 - ripe), [(0.1, "#8e0d14"), (0.4, "#c01c1f"), (0.7, "#dd3b30"), (1, "#f0826a")])
seed_ = mix("#d9a63a", "#f0d27a", 0.6 * r + 0.4 * hair)
material(relief=0.03, tile_size=0.05, base=surface(albedo=mix(skin, seed_, b.seed), roughness=0.16 + 0.1 * hair + 0.2 * b.seed, height=0.75 - 0.5 * b.dent + 0.3 * b.seed + 0.08 * soft))
