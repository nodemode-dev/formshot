# Profiled metal sheet, 2.4 m across: square box ribs in pairs with a broad flat pan between, moss green coil coating, chalky where the sun has been
fade  = 0.35       # sun-chalked patches
dents = 0.4        # dents between the ribs
@pixel(units=14, out="height id")
def ribs(x, y):
    u = x % 2
    a = min(abs(u - 0.55), abs(u - 1.05))
    return smoothstep(a, 0.17, 0.11), 1 + floor(x / 2)
b    = ribs()
soft = fbm(freq=4, octaves=8, gain=0.66, seed=13)
can  = fbm(freq=7, octaves=3, gain=0.45, seed=14)
run  = aniso_noise(scale=(70, 4), octaves=5, gain=0.68, seed=15)
d    = fine_detail(size=0.02, specks=0.25, pits=0.15, seed=16)
screw = points([(0.5, 0.25), (0.5, 0.75)], repeat=(6, 1), size=0.004, profile="dome", seed=17)
coat = mix("#324233", "#4f6350", 0.5 * soft + 0.5 * d.tone)
coat = mix(mix(coat, "#61765f", soft.smoothstep(0.45, 0.75) * fade), "#5b5148", run.smoothstep(0.6, 0.85) * 0.3)
coat = mix(coat, "#8d9092", screw.height.smoothstep(0.1, 0.4))
material(relief=0.016, tile_size=2.4, base=surface(albedo=coat, roughness=0.42 + 0.2 * soft + 0.1 * d.tone, height=0.8 * b.height + 0.12 * dents * can + 0.12 * screw.height))
