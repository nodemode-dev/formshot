# Profiled metal sheet, 2.4 m across: pressed trapezoid ribs with screws in rows, pre-weathered zinc coil coating, chalky where the sun has been
fade  = 0.35       # sun-chalked patches
dents = 0.4        # dents between the ribs
@pixel(units=12, out="height id")
def ribs(x, y):
    a = abs(x - floor(x) - 0.5) * 2
    minor = smoothstep(abs(a - 0.86), 0.06, 0.0) * 0.12
    return smoothstep(a, 0.46, 0.3) + minor, 1 + floor(x)
b    = ribs()
soft = fbm(freq=4, octaves=8, gain=0.66, seed=2)
can  = fbm(freq=7, octaves=3, gain=0.45, seed=3)
run  = aniso_noise(scale=(70, 4), octaves=5, gain=0.68, seed=4)
d    = fine_detail(size=0.02, specks=0.25, pits=0.15, seed=5)
screw = points([(0.5, 0.25), (0.5, 0.75)], repeat=(6, 1), size=0.004, profile="dome", seed=6)
coat = mix("#6d7478", "#8d9498", 0.5 * soft + 0.5 * d.tone)
coat = mix(mix(coat, "#9da4a8", soft.smoothstep(0.45, 0.75) * fade), "#5b5148", run.smoothstep(0.6, 0.85) * 0.3)
coat = mix(coat, "#8d9092", screw.height.smoothstep(0.1, 0.4))
material(relief=0.016, tile_size=2.4, base=surface(albedo=coat, roughness=0.42 + 0.2 * soft + 0.1 * d.tone, height=0.8 * b.height + 0.12 * dents * can + 0.12 * screw.height))
