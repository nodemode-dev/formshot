# Nero Marquina, 1.5 m across: black marble crossed by sharp white calcite, thick and hair-thin, faint fossils in the ground
white_veins = 0.6  # how much calcite runs through it
long  = fractures(mode="lines", count=4, angle=35, angle_spread=30, strands=2, width=0.007, width_var=0.9, wiggle=0.6, branches=0.8, reach=0.2, rough=0.4, seed=1).depth
net   = fractures(mode="network", scale=5, width=0.002, width_var=0.9, wiggle=0.6, branches=0.8, rough=0.3, seed=2).depth
some  = fbm(freq=4, octaves=6, gain=0.6, seed=3)
shell = scatter(count=300, shape="line", size=0.02, scale=(0.3, 1), aspect=0.12, evenness=0.1, seed=4)
d     = fine_detail(size=0.012, specks=0.35, pits=0.05, seed=5)
black = mix("#151416", "#2a292b", 0.6 * d.tone + 0.4 * some)
black = mix(black, "#4a4846", shell * some.smoothstep(0.45, 0.65) * 0.5)
vein  = max(long.smoothstep(0.1, 0.7), net.smoothstep(0.2, 0.9) * some.smoothstep(0.35, 0.6) * 0.8) * (0.4 + white_veins)
material(relief=0.0005, tile_size=1.5, base=surface(albedo=mix(black, "#e6e1d8", vein.clamp()), roughness=0.09 + 0.08 * d.tone + 0.08 * vein, height=0.5 + 0.1 * d.height))
