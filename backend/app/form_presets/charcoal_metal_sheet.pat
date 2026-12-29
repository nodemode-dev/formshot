# Profiled metal sheet, 2.4 m across: folds that lean one way like a sawtooth, charcoal coil coating, chalky where the sun has been
fade  = 0.35       # sun-chalked patches
dents = 0.4        # dents between the ribs
@pixel(units=9, out="height id")
def ribs(x, y):
    a = x - floor(x)
    return smoothstep(a, 0.0, 0.08) * (1 - 0.75 * a), 1 + floor(x)
b    = ribs()
soft = fbm(freq=4, octaves=8, gain=0.66, seed=13)
can  = fbm(freq=7, octaves=3, gain=0.45, seed=14)
run  = aniso_noise(scale=(70, 4), octaves=5, gain=0.68, seed=15)
d    = fine_detail(size=0.02, specks=0.25, pits=0.15, seed=16)
screw = points([(0.5, 0.25), (0.5, 0.75)], repeat=(6, 1), size=0.004, profile="dome", seed=17)
coat = mix("#26282b", "#3c3f43", 0.5 * soft + 0.5 * d.tone)
coat = mix(mix(coat, "#4a4d51", soft.smoothstep(0.45, 0.75) * fade), "#5b5148", run.smoothstep(0.6, 0.85) * 0.3)
coat = mix(coat, "#8d9092", screw.height.smoothstep(0.1, 0.4))
material(relief=0.016, tile_size=2.4, base=surface(albedo=coat, roughness=0.42 + 0.2 * soft + 0.1 * d.tone, height=0.8 * b.height + 0.12 * dents * can + 0.12 * screw.height))
