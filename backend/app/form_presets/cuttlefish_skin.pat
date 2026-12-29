# Cuttlefish skin, 10 cm across: rippling zebra lines made of thousands of tiny colour dots, white bars, small raised papillae
dark = 0.6         # how dark the display is
flow = vec2(fbm(freq=3, octaves=3, gain=0.45, seed=2241) - 0.5, fbm(freq=3, octaves=3, gain=0.45, seed=2242) - 0.5)
lay  = warp(aniso_noise(scale=(4, 22), octaves=2, gain=0.4, seed=2243), by=flow, amount=0.12)
dots = worley(scale=110, jitter=0.9, seed=2244)
dot2 = worley(scale=70, jitter=0.9, seed=2245)
r    = tile_random(dots.id, seed=2246).value
zone = lay.smoothstep(0.42, 0.6)
size = 0.12 + 0.55 * zone * (0.5 + 0.8 * dark)
brown = (size + 0.15 * (r - 0.5) - dots.f1).smoothstep(0, 0.12)
gold = (0.3 - dot2.f1).smoothstep(0, 0.1)
bar  = (0.4 - lay).smoothstep(0, 0.05)
pap  = scatter(count=60, evenness=0.7, size=0.017, scale=(0.5, 1), profile="cone", softness=1, seed=2247).height
fine = fbm(freq=60, octaves=5, gain=0.75, seed=2248)
base = mix("#c4b09a", "#e6d9c6", fine)
base = mix(base, "#efece4", bar * 0.8)
col  = mix(base, "#d99a4a", gold * 0.55 * (1 - bar))
col  = mix(col, mix("#4a2a22", "#7a4632", r), brown * 0.92)
material(relief=0.025, tile_size=0.1, base=surface(albedo=col, roughness=0.24 + 0.14 * fine, height=0.6 * pap + 0.18 * lay + 0.06 * brown + 0.08 * fine))
