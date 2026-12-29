# Cosmatesque floor of nested triangles, 1 m across: triangles inside triangles inside triangles, white marble, red porphyry, green serpentine and yellow stone
polish = 0.55       # how much shine is left
veins  = 0.25       # how strongly the stone is veined
shades = ["#ddd6c6", "#3c5f4c", "#6d2c33", "#c29648", "#7a3238", "#2f3b46", "#4f7059"]
@pixel(units=5, out="height id edge kind_color uv")
def lay(x, y):
    h = 0.8333333
    g = y / h
    b = x - g * 0.5
    m, n = floor(b), floor(g)
    f, w = b - m, g - n
    down = f + w > 1
    if down:
        f, w = 1 - f, 1 - w
    c = 1 - f - w
    k, size, who, done = 0, 1, 1, 0
    for q in range(3):
        if done < 0.5:
            if f > 0.5:
                f, w, c, size, who = 2 * f - 1, 2 * w, 2 * c, size / 2, who * 4 + 1
            elif w > 0.5:
                f, w, c, size, who = 2 * f, 2 * w - 1, 2 * c, size / 2, who * 4 + 2
            elif c > 0.5:
                f, w, c, size, who = 2 * f, 2 * w, 2 * c - 1, size / 2, who * 4 + 3
            else:
                f, w, c, done, k = 0.5 - f, 0.5 - w, 0.5 - c, 1, 1 + q + 3 * down
                who = who * 4
    e = min(min(f, w), c) * size * 0.8
    row = (n + 12) % 6
    me = 1 + who + 300 * (down + 2 * ((m + floor((n - row) / 2) + 20) % 5) + 10 * row)
    return smoothstep(e, 0.006, 0.02), me, e, shades[k], (0.2 * (f - w), 0.2 * c)
t    = lay()
r    = tile_random(t.id, seed=871).value
d    = fine_detail(id=t.id, size=0.04, specks=0.35, pits=0.2, cracks=0.15, seed=625)
vein = warp(fbm(freq=6, octaves=7, gain=0.6, mode="ridged", seed=539), amount=0.05, freq=6, octaves=4, seed=846).smoothstep(0.6, 0.95)
cloud = fbm(freq=13, octaves=6, gain=0.62, seed=688)
stone = t.kind_color * (0.62 + 0.76 * d.tone) * (1 + 0.35 * (r - 0.5) + 0.5 * (cloud - 0.5))
stone = mix(stone, mix("#e8e2d6", "#3a3530", r.threshold(0.75)), vein * veins * (0.3 + 0.7 * tile_random(t.id, seed=170).value))
joint = mix("#7d776b", "#a39c8e", d.tint)
material(relief=0.002, tile_size=1, base=surface(albedo=mix(joint, stone, t.height),
    roughness=mix(0.92, 0.5 - 0.36 * polish + 0.12 * d.tone + 0.08 * cloud, t.height), height=0.8 * t.height + 0.08 * d.height + 0.07 * r))
