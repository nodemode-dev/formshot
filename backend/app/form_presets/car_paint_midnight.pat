# Metallic car paint, 30 cm across: midnight blue with fine flake under deep clear coat, wash swirls, stray dust nibs
swirls = 0.35      # wash marks in the clear coat
flake = worley(scale=200, seed=1)
r    = tile_random(flake.id, seed=2).value
soft = fbm(freq=4, octaves=4, gain=0.5, seed=3)
peel = fbm(freq=44, octaves=2, gain=0.4, seed=4)
hair = scratches(count=1400, length=(0.02, 0.09), width=0.0005, angle_spread=180, curve=0.7, seed=5)
nib  = scatter(count=14, size=0.003, scale=(0.3, 1), softness=1, seed=6)
col  = mix("#101d3c", "#2c4a86", 0.5 * r + 0.3 * soft) + (r - 0.93).smoothstep(0, 0.07) * 0.22
material(relief=0.0008, tile_size=0.3, base=surface(albedo=col, metallic=0, roughness=0.045 + 0.05 * hair * swirls + 0.02 * r, height=0.5 + 0.25 * peel + 0.3 * nib - 0.03 * hair))
