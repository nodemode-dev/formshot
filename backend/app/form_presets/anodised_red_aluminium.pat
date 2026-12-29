# Red anodised aluminium, 15 cm across: fine lathe-dull satin under deep transparent dye, bright nicks where it was knocked
nicks = 0.4        # knocks through the dye
sat  = fbm(freq=128, octaves=3, gain=0.95, seed=1)
draw = aniso_noise(scale=(300, 10), octaves=3, gain=0.7, seed=2)
soft = fbm(freq=4, octaves=5, gain=0.55, seed=3)
hit  = scatter(count=int(50 * nicks), size=0.012, scale=(0.15, 1), softness=1, rough=0.8, seed=4)
scr  = scratches(count=int(70 * nicks), length=(0.02, 0.12), width=0.0011, angle_spread=180, breakup=0.3, seed=5)
bare = max(hit.height.smoothstep(0.35, 0.5), scr.smoothstep(0.55, 0.75))
col  = mix("#d8443f", "#ee7a72", 0.4 * sat + 0.3 * draw + 0.3 * soft)
material(relief=0.0016, tile_size=0.15, base=surface(albedo=mix(col, "#d4d5d6", bare), metallic=1, roughness=0.3 + 0.1 * sat + 0.05 * draw - 0.1 * bare, height=0.6 + 0.12 * sat + 0.08 * draw - 0.35 * hit.height - 0.2 * scr))
