# Reeded glass, 20 cm across: narrow rolled flutes, hammered back, water spots, cold green edge tint
spots = 0.3        # dried water spots
flute = waves(shape="sine", freq=(22, 0))
ham  = worley(scale=34, bend=0.6, seed=1).f1
soft = fbm(freq=5, octaves=6, gain=0.6, seed=2)
drop = scatter(count=int(300 * spots), size=0.012, scale=(0.2, 1), softness=0.5, seed=3)
ringd = (0.25 - abs(drop.height - 0.3)).smoothstep(0, 0.2) * drop.height.smoothstep(0.02, 0.1)
h    = flute.pow(0.55)
col  = mix("#8fb0a8", "#dfece8", 0.6 * h + 0.25 * ham + 0.15 * soft)
material(relief=0.018, tile_size=0.2, base=surface(albedo=mix(col, "#eef2f0", ringd * 0.5), roughness=0.05 + 0.06 * soft + 0.3 * ringd, height=0.9 * h + 0.08 * ham))
