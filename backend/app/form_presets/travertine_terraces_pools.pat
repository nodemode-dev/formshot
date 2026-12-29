# Travertine terraces, 12 m across: stepped white basins with raised rims, turquoise water brimming in each, ribbed drip walls below
pools = 0.6        # how full the basins stand
@pixel(units=6, out="h water wall")
def steps(x, y):
    s = 0.5 + 0.55 * noise(x, y, 3, 3, 141) + 0.22 * noise(x, y, 1.2, 1.2, 142) + 0.07 * abs(noise(x, y, 0.42, 0.42, 143)) + 0.015 * fbm(x, y, 0.2, 0.2, 144)
    z = s * 7
    n = floor(z)
    f = z - n
    wall = smoothstep(f, 0.58, 1.0)
    rim = smoothstep(f, 0, 0.05) * smoothstep(f, 0.2, 0.08)
    h = (n + 0.95 * wall ** 0.6 + 0.24 * rim) / 7
    return h, smoothstep(f, 0.12, 0.17) * smoothstep(f, 0.66, 0.58), wall * (1 - smoothstep(f, 0.99, 1))
t    = steps()
drip = fbm(freq=60, octaves=4, gain=0.7, mode="ridged", seed=145)
beads = worley(scale=60, bend=0.2, seed=146)
d    = fine_detail(size=0.02, specks=0.25, pits=0.3, seed=147)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=148)
lime = mix("#d9cdb8", "#f0ece2", 0.5 * drip + 0.5 * d.tone)
lime = mix(lime, "#c89a63", t.wall * (soft - 0.4).smoothstep(0, 0.2) * 0.7)
wat  = t.water * (soft + pools - 0.55).smoothstep(0, 0.08)
blue = ramp(t.water * soft, [(0.2, "#a9d5cf"), (0.45, "#6fbcc0"), (0.65, "#4a9fae")])
h    = t.h + 0.02 * drip * (0.3 + t.wall) - 0.008 * beads.f1
material(relief=0.13, tile_size=12, base=surface(albedo=mix(lime, blue, wat), roughness=mix(0.7, 0.05, wat), height=h + 0.004 * d.height * (1 - wat)))
