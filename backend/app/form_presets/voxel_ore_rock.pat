# Voxel ore rock, 4 m across: grey stone cubes set in and out, each a mosaic of small square grains, veins of copper, sapphire and gold grains
ore  = 0.5         # richness of the ore
@pixel(units=128, out="height id grain ore_")
def rock(x, y):
    x, y = x + 7.5, y + 7.5
    i, j = floor(x / 16), floor(y / 16)
    a, b = i % 8, j % 8
    u, v = floor(x), floor(y)
    k = 1 + a + 8 * b
    g = 0.5 * rnd(floor(x / 2) % 64, floor(y / 2) % 64, 651) + 0.35 * rnd(u % 128, v % 128, 652) + 0.3 * rnd(floor(x / 4) % 32, floor(y / 4) % 32, 653)
    m = 0
    if rnd(a, b, 654) < 0.6 * ore:
        m = 1 + floor(rnd(a, b, 655) * 2.999)
        on = 0
        for n in range(4):
            cx, cy = floor(3 + 10 * rnd(k, n, 656)), floor(3 + 10 * rnd(k, n, 657))
            f = abs(u - 16 * i - cx) + abs(v - 16 * j - cy)
            on = max(on, f < 2 + floor(2 * rnd(k, n, 658)) + (rnd(u % 128, v % 128, 659) > 0.6))
        m *= on
    e = min(min(x - 16 * i, 16 - x + 16 * i), min(y - 16 * j, 16 - y + 16 * j))
    return 0.35 + 0.4 * floor(3 * rnd(a, b, 660)) / 2 + 0.06 * floor(g * 5) + 0.12 * (m > 0) - 0.05 * smoothstep(e, 0.7, 0.3), k, g, m
s    = rock()
fine = fbm(freq=60, octaves=4, gain=0.75, seed=661)
st   = ramp(s.grain, [(0, "#5c5f66"), (0.35, "#74777d"), (0.55, "#878a8e"), (0.8, "#9da0a2")], interpolation="constant") * (0.82 + 0.3 * tile_random(s.id, seed=662).value)
oc   = ramp(s.ore_ / 3, [(0, "#c87848"), (0.5, "#3f74cc"), (0.9, "#edc04a")], interpolation="constant") * (0.7 + 0.6 * s.grain)
on   = s.ore_.threshold(0.5)
material(relief=0.05, tile_size=4.0, base=surface(albedo=mix(st, oc, on), roughness=mix(0.86, 0.28, on) + 0.08 * fine, height=s.height, emissive=oc * on * 0.12))
