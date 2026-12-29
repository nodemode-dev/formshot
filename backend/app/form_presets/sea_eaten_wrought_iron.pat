# Sea-eaten wrought iron, 30 cm across: iron from a wreck, the slag fibres standing out like weathered wood, deep furrows, orange and black rust
eaten = 0.55       # depth of the furrows
flow = warp(aniso_noise(scale=(3, 26), octaves=6, gain=0.66, seed=103), amount=0.035, freq=3, octaves=3, seed=110)
fib  = warp(aniso_noise(scale=(4, 90), octaves=4, gain=0.75, seed=117), amount=0.03, freq=3, octaves=3, seed=124)
hole = scatter(count=40, shape="leaf", size=0.09, scale=(0.3, 1), aspect=0.25, angle_spread=16, softness=1, rough=0.9, seed=131)
h    = flow.auto_levels() * 0.75 + 0.3 * fib - 0.5 * hole.height
d    = fine_detail(size=0.02, specks=0.5, pits=0.5, seed=138)
rust = palette(colors=["#5b3222", "#8a4f2d", "#b2703d", "#3c2a25", "#75422a"], size=0.09, speckle=0.4, seed=145) * (0.5 + d.tone)
low  = (0.42 - h).smoothstep(0, 0.35)
crest = (h - 0.62).smoothstep(0, 0.25)
salt = 0.25        # dried salt on the crests
material(relief=0.09, tile_size=0.3, base=surface(albedo=mix(mix(rust, "#2b2422", low * 0.7), mix("#8e8378", "#d6cfc2", d.tone), (crest * salt * 1.6 * fib.smoothstep(0.35, 0.65)).clamp()), metallic=0, roughness=0.84 + 0.12 * d.tone - 0.15 * crest, height=0.3 + (0.4 + eaten) * h + 0.06 * d.height))
