# Verona red, 1.8 m across: brick red with paler nodules, polished
veins = 0.6        # strength of the veins
gloss = 0.9       # polish of the surface
d    = fine_detail(size=0.02, specks=0.4, pits=0.08, seed=57)
line = warp(fbm(freq=9, octaves=7, gain=0.55, seed=73), amount=0.12, freq=3, octaves=4, seed=74).smoothstep(0.56, 0.78) * 0.8
stone = palette(colors=[(0.0, "#a4513b"), (0.33, "#b8654c"), (0.67, "#c97d62"), (1.0, "#8c4030")], size=0.22, speckle=0.3, seed=59) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#e3bfa4", (line * veins * 1.6).clamp())
material(relief=0.0006, tile_size=1.8, base=surface(albedo=stone, roughness=((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), height=0.5 + 0.12 * d.height))
