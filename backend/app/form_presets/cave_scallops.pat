# Scalloped cave wall, 1.5 m across: limestone licked by a fast stream: spoon-shaped hollows with sharp rims, steep upstream and flat downstream

deep = 0.6         # how deep the hollows are
@pixel(units=8, out="high id")
def spoon(x, y):
    best, who = 9, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 16) % 8, (j + 16) % 8
            me = 1 + u + 8 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 1224) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 1225) - 0.5)
            l = 0.75 + 0.35 * rnd(u, v, 1221)
            sx = px / l
            sx = sx / (1.25 if sx > 0 else 0.75)
            z = (sx * sx + (py / (l * 0.8)) ** 2) * 1.15 + 0.5 * rnd(u, v, 1222) + 0.12 * fbm(x, y, 1, 1, 1223, 3)
            if z < best:
                best, who = z, me
    return best, who
s = spoon()
own = tile_random(s.id, seed=1228).value
d = fine_detail(size=0.025, specks=0.5, pits=0.25, seed=1229)
bed = warp(aniso_noise(scale=(2, 14), octaves=4, gain=0.6, seed=1230), amount=0.03, freq=3, seed=1231)
stone = ramp(0.6 * bed + 0.4 * own, [(0.2, "#8f8b82"), (0.45, "#a8a296"), (0.65, "#bfb8a9"), (0.85, "#99907f")])
rim = s.high.smoothstep(0.75, 1.15)
stone = mix(stone, "#d3ccbd", 0.5 * rim) * (0.58 + 0.84 * d.tone)
material(relief=0.12, tile_size=1.5, base=surface(albedo=stone, roughness=0.46 + 0.22 * d.tone, height=0.1 + deep * 0.75 * s.high + 0.05 * d.height))
