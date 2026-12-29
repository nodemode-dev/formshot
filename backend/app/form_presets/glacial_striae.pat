# Glacier-polished rock, 1.5 m across: bedrock shaved smooth by ice: long parallel scratches, crescent bruises and rough plucked patches

plucked = 0.4      # rough places where rock was torn off
a = scratches(count=260, length=(0.2, 0.5), width=0.004, width_var=0.8, angle=12, angle_spread=7, seed=1261)
b = scratches(count=60, bundle_size=14, bundle_width=0.05, fan=1, length=(0.25, 0.5), width=0.0018, angle=12, angle_spread=6, seed=1262)
c = scratches(count=26, length=(0.15, 0.4), width=0.012, width_var=0.6, angle=14, angle_spread=5, profile="round", seed=1263)
@pixel(units=4, out="moon")
def chat(x, y):
    mn = 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 8) % 4, (j + 8) % 4
            if rnd(u, v, 1268) < 0.45:
                me = 1 + u + 4 * v
                px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 1265) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 1266) - 0.5)
                qx, qy = px * 0.978 + py * 0.208, py * 0.978 - px * 0.208
                for q in range(4):
                    r = hypot(qx + 0.16 * q - 0.1, qy) 
                    sz = 0.16 * (1 - 0.12 * q)
                    mn = max(mn, smoothstep(abs(r - sz + 0.02 * noise(x, y, 0.2, 0.2, 1264)), 0.016, 0.004) * smoothstep(-qx - 0.16 * q + 0.1, 0.02, 0.09))
    return mn
m = chat()
pl = broken_plates(size=0.16, stretch=2, angle=0, amount=0.6, tilt=1, seed=1270)
where = colonies(size=0.13, amount=0.12 + 0.35 * plucked, lobes=0.4, edge=0.8, seed=1271).mask
swell = fbm(freq=2, octaves=4, seed=1272)
grit = fbm(freq=60, octaves=5, gain=0.75, seed=1273)
d = fine_detail(size=0.02, specks=0.5, pits=0.12, seed=1274)
rock = palette(colors=[(0, "#7c7f80"), (0.45, "#8d8f8e"), (0.75, "#6c6e71"), (0.93, "#95876f")], size=0.25, seed=1275)
cut = max(a, 0.7 * b, c)
stone = mix(rock, "#b4b5b1", 0.5 * cut * (1 - where) + 0.7 * m * (1 - where))
stone = mix(stone, "#5e5b56", 0.35 * where) * (0.6 + 0.6 * d.tone + 0.2 * grit)
material(relief=0.025, tile_size=1.5, base=surface(albedo=stone, roughness=mix(0.34, 0.85, where) + 0.12 * d.tone + 0.15 * cut,
    height=0.55 + 0.35 * swell + (1 - where) * (-0.1 * a - 0.05 * b - 0.18 * c - 0.12 * m) + where * (0.5 * pl.height - 0.42) + 0.04 * d.height))
