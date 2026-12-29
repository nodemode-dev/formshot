# Plaited loaf with poppy seeds, 20 cm across: three strands of milk bread braided over each other, egg-washed brown, blue-black seeds
seeds_ = 0.5       # poppy seeds
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=2, out="height id a")
def braid(x, y):
    best, me, aa = 0, 0, 0
    i = floor(x)
    px = x - i - 0.5
    for k in range(3):
        ph = 6.2832 * (y / 2 * 2 + k / 3 + 0.5 * i)
        c = 0.27 * sin(ph)
        sl = 0.27 * cos(ph) * 6.2832
        d = (px - c) / sqrt(1 + 0.45 * sl * sl)
        z = 0.5 + 0.5 * cos(2 * ph)
        w = 0.185
        if abs(d) < w:
            h = 0.1 + 0.42 * z + 0.42 * sqrt(1 - (d / w) ** 2)
            if h > best:
                best, me, aa = h, 1 + k + 3 * i, d
    return best, me, aa
p    = braid()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=215)
fib  = warp(aniso_noise(scale=(50, 9), octaves=4, gain=0.7, seed=222), amount=0.03, freq=3, seed=231)
sd   = scatter(density=p.height.smoothstep(0.4, 0.8), count=int(3800 * seeds_ + 30), size=0.0042, scale=(0.6, 1), value=(0.8, 1), seed=239)
on   = sd.height.smoothstep(0.1, 0.4)
crust = ramp(0.35 * soft + 0.6 * p.height + 0.2 * fib, [(0.2, "#f0d49a"), (0.45, "#dba24f"), (0.7, "#b06a26"), (1, "#7d4015")])
material(relief=0.055, tile_size=0.2, base=surface(albedo=(mix(mix(crust, "#6b3d14", p.height.smoothstep(0.15, 0.02)), mix("#2d3038", "#565b66", tile_random(sd.id, seed=250).value), on)) * (1 - 0.4 * vary * tile_random(p.id, seed=257).value),
    roughness=mix(0.24 + 0.18 * fib, 0.6, on), height=(p.height + 0.03 * fib + 0.035 * sd.height) * (0.4 + 1.2 * depth)))
