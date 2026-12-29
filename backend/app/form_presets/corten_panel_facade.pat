# Weathering steel panels, 4 m across: corten sheets with narrow open joints, velvety orange-brown rust, darker plates among them and long drip marks
runs = 0.5         # rust running down
shades = 0.6       # how much the plates differ
@pixel(units=12, out="e id")
def lay(x, y):
    x, y = (x + 1.3) % 12, (y + 1.1) % 12
    i = floor(x / 3)
    v = y + 4 * rnd(i, 1, 2) * 0 + 2.0 * (i % 2) + 1.0 * floor((i % 4) / 2)
    j = floor(v / 6)
    a, b = x - 3 * i, v - 6 * j
    cut = 2.0 + 1.5 * rnd(i, j % 2, 4)
    k = b > cut
    e = min(min(a, 3 - a), min(min(b, 6 - b), abs(b - cut)))
    return e, 1 + i + 4 * (j % 2) + 8 * k
w    = lay()
own  = tile_random(w.id, seed=1721).value
o2   = tile_random(w.id, seed=1722).value
f    = fbm(freq=5, octaves=9, gain=0.72, seed=1723)
fine = fbm(freq=80, octaves=6, gain=0.88, seed=1724)
bloom = colonies(size=0.03, amount=0.5, levels=4, porosity=0.5, feather=0.6, grain=0.006, seed=1725).mask
run  = warp(aniso_noise(scale=(90, 3), octaves=5, gain=0.7, seed=1726), amount=0.010, freq=7, seed=1727)
on   = w.e.smoothstep(0.028, 0.045)
wall = ramp((0.5 * f + 0.35 * fine + shades * 0.55 * (own - 0.5) + 0.08).clamp(), [(0.2, "#5a3020"), (0.4, "#86472a"), (0.55, "#a65c33"), (0.75, "#c27c48")])
wall = mix(wall, "#6d3a28", 0.4 * bloom)
wall = mix(wall, "#3d2a22", (0.9 * runs * run.smoothstep(0.55, 0.8)).clamp(0, 0.8))
wall = mix(wall, "#cf9562", 0.5 * runs * run.smoothstep(0.38, 0.2))
wall = mix("#2a211d", wall, on)
material(relief=0.006, tile_size=4, base=surface(albedo=wall, roughness=0.9, height=on * (0.85 + 0.15 * o2) + 0.10 * fine + 0.08 * bloom))
