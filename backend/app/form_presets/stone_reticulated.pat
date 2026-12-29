# Reticulated stone, 50 cm across: limestone cut into a raised net of even bands round sunk crooked cells with stippled floors

net = 0.45         # width of the raised net
w = worley(scale=8, jitter=0.75, bend=0.22, seed=1341)
wide = 0.06 + 0.16 * net
cell = (w.border - wide).smoothstep(0, 0.035)
round_ = (1 - (w.border / wide).clamp().pow(2)).clamp().pow(0.5)
peck = worley(scale=64, seed=1343)
pits_ = (0.42 - peck.f1).smoothstep(0, 0.3) * cell
d = fine_detail(size=0.02, specks=0.5, pits=0.1, seed=1344)
rock_ = palette(colors=[(0, "#d9d5cc"), (0.5, "#e6e2d9"), (0.8, "#c9c4b9"), (0.95, "#d3c2a4")], size=0.2, seed=1345) * (0.58 + 0.84 * d.tone)
stone = mix(rock_, "#9c9280", cell * (0.28 + 0.4 * pits_))
material(relief=0.026, tile_size=0.5, base=surface(albedo=stone, roughness=0.7 + 0.14 * d.tone, height=0.72 - 0.5 * cell + 0.12 * round_ + 0.05 * d.height - 0.1 * pits_))
