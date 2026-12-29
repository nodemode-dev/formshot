# Micro-chip plaster, 80 cm across: marble dust and small chips polished flush
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=1)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=2)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=3)
w    = worley(scale=60, bend=0.3, seed=4)
pr   = tile_random(w.id, seed=5).value
on   = w.border.smoothstep(0.12, 0.16) * (0.35 - pr).smoothstep(0, 0.01)
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#cda99a"), (0.33, "#d9b9ab"), (0.67, "#e3c8bc"), (1.0, "#edd7cd")]) * (0.75 + 0.5 * d.tone)
coat = mix(coat, ramp(pr * 2.8, [(0, "#f1ece4"), (0.35, "#8c5f52"), (0.7, "#c79b6a")], interpolation="constant"), on * 0.85)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.0008, tile_size=0.8, base=surface(albedo=coat, roughness=0.3 + 0.08 * d.tone, height=0.5 + 0.1 * soft))
