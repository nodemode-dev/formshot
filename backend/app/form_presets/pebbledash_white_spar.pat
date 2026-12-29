# Spar dash, 60 cm across: white crushed spar thrown into wet render
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=1)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=2)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=3)
p    = scatter(count=2600, shape="chip", size=0.02, scale=(0.35, 1), evenness=0.25, softness=1, value=(0.6, 1), seed=4)
pr   = tile_random(p.id, seed=5).value
on   = p.height.smoothstep(0.1, 0.25)
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#eeece7"), (0.33, "#d3d1ca"), (0.67, "#e2e0da"), (1.0, "#c2c0b9")]) * (0.75 + 0.5 * d.tone)
coat = mix("#a39b8c" * (0.7 + 0.5 * fine), ramp(pr, [(0.0, "#d3d1ca"), (0.33, "#e2e0da"), (0.67, "#c2c0b9"), (1.0, "#eeece7")]) * (0.6 + 0.8 * d.tone), on)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.016, tile_size=0.6, base=surface(albedo=coat, roughness=0.9 + 0.08 * d.tone, height=max(p.height, 0.2 + 0.1 * fine)))
