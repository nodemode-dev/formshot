# Redwood lace burl, 45 cm across: a pink-red lace of bright folds, each fold wrapped round a darker heart
lace  = 0.6  # brightness of the lace
c    = worley(scale=15, bend=0.55, seed=8102)
k    = worley(scale=34, bend=0.6, seed=7628)
fold = 0.65 * c.edge.smoothstep(0, 0.45) + 0.35 * k.edge.smoothstep(0, 0.5)
rib  = 0.5 + 0.5 * sin((c.f1 * 5 + 0.7 * k.f1) * 6.2832)
silk = warp(fbm(freq=60, octaves=4, gain=0.8, seed=6666), by_slope=c.f1, amount=0.03)
t    = (0.55 * (1 - fold) * (0.6 + lace) + 0.2 * rib + 0.3 * silk).clamp()
wood = ramp(t, [(0.05, "#5e2318"), (0.3, "#8d3b28"), (0.55, "#b9654a"), (0.85, "#dfa283")])
material(relief=0.0006, tile_size=0.45, base=surface(albedo=wood, roughness=0.18 + 0.12 * fold, height=0.5 + 0.12 * (1 - fold) + 0.06 * silk))
