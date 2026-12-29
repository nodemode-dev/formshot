# Elephant hide, 50 cm across: deep crossing folds that cut the skin into cushions, dry grey-brown, dust in the creases
dust = 0.5         # pale dust in the folds
c1   = fractures(mode="network", scale=7, width=0.018, width_var=0.6, wiggle=0.5, branches=0.9, reach=0.16, rough=0.25, seed=1).depth
c2   = fractures(mode="network", scale=18, width=0.007, width_var=0.6, wiggle=0.5, branches=0.6, reach=0.06, rough=0.25, seed=2).depth
bump = worley(scale=80, bend=0.5, seed=3)
peb  = (1 - bump.f1).clamp()
soft = fbm(freq=5, octaves=7, gain=0.64, seed=4)
h    = 0.85 - 0.5 * c1.blur(0.002) - 0.24 * c2 + 0.12 * peb
col  = palette(colors=[(0, "#6b635b"), (0.5, "#7d7469"), (1, "#5a534d")], size=0.12, seed=5) * (0.6 + 0.35 * peb + 0.3 * soft)
col  = mix(col, "#b8a58a", max(c1, 0.6 * c2) * soft.smoothstep(0.35, 0.65) * dust)
material(relief=0.035, tile_size=0.5, base=surface(albedo=col, roughness=0.88, height=h + 0.08 * soft))
