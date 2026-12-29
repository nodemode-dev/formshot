# Pebbledash, 60 cm across: small stones thrown into wet render
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=1)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=2)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=3)
p    = scatter(count=2600, shape="pebble", size=0.02, scale=(0.35, 1), evenness=0.25, softness=1, value=(0.6, 1), seed=4)
pr   = tile_random(p.id, seed=5).value
on   = p.height.smoothstep(0.1, 0.25)
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#d0c6b5"), (0.33, "#9d8d75"), (0.67, "#b8ab97"), (1.0, "#7f7263")]) * (0.75 + 0.5 * d.tone)
coat = mix("#a39b8c" * (0.7 + 0.5 * fine), ramp(pr, [(0.0, "#9d8d75"), (0.33, "#b8ab97"), (0.67, "#7f7263"), (1.0, "#d0c6b5")]) * (0.6 + 0.8 * d.tone), on)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.016, tile_size=0.6, base=surface(albedo=coat, roughness=0.9 + 0.08 * d.tone, height=max(p.height, 0.2 + 0.1 * fine)))
