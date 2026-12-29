# Carved celadon, 24 cm across: overlapping lotus petals cut into the clay under jade green glaze that pools dark in the lines
pool = 0.6         # how dark the glaze pools
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=6, out="lift cut id")
def petals(x, y):
    top = floor(y + 0.75)
    for k in range(3):
        j = top - k
        m = j % 6
        off = 0.5 * (m % 2)
        i = floor(x - off)
        a = x - off - i - 0.5
        s = (j + 1 - y) / 1.75
        w = 0.5 * (1 - s ** 3.2) ** 0.8 - 0.09 * s * s * (1 - s)
        if s > 0 and s < 1 and abs(a) < w:
            e = min(w - abs(a), (1 - s) * 0.9)
            mid = smoothstep(abs(a), 0.028, 0.008) * smoothstep(s, 0.92, 0.8)
            vs = abs(a) * 8 / (0.35 + w) - 1.2 * s
            v2 = smoothstep(abs(vs - round(vs)), 0.14, 0.04) * smoothstep(e, 0.09, 0.14) * smoothstep(abs(a), 0.06, 0.1)
            rim = smoothstep(abs(e - 0.07), 0.024, 0.008)
            return 0.3 + 0.3 * s + 0.25 * smoothstep(e, 0, 0.1), max(max(mid, 0.6 * v2), rim), 1 + i % 6 + 6 * m
    return 0.1, 1, 0
p    = petals()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=844)
cut2 = p.cut.blur(0.002)
deep = (p.lift.blur(0.02) - p.lift).smoothstep(0, 0.12)
bub  = scatter(count=900, size=0.0022, scale=(0.2, 1), softness=1, seed=855)
material(relief=0.016, tile_size=0.24, base=surface(albedo=(mix(ramp(0.55 * p.lift + 0.45 * soft, [(0.1, "#7fa38a"), (0.45, "#9cbca0"), (0.85, "#c2d6bd")]), "#4d7562", (max(cut2, deep) * (0.3 + 0.8 * pool)).clamp())) * (1 - 0.4 * vary * tile_random(p.id, seed=862).value),
    roughness=0.1 + 0.08 * soft, height=(p.lift - 0.14 * cut2 + 0.03 * soft - 0.02 * bub.height) * (0.4 + 1.2 * depth)))
