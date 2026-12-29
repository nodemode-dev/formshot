# Whiteboard, 80 cm across: glossy white board with ghosts of old marker
ghosts = 0.5       # old marker left behind
soft = fbm(freq=4, octaves=6, gain=0.6, seed=1)
wipe = warp(aniso_noise(scale=(4, 26), octaves=5, gain=0.62, seed=2), amount=0.06, freq=3, octaves=2, seed=3)
ink  = scratches(count=90, length=(0.05, 0.3), width=0.0045, angle_spread=60, curve=1.0, seed=4).blur(0.004)
red  = scratches(count=40, length=(0.05, 0.3), width=0.0045, angle_spread=90, curve=1.0, seed=5).blur(0.004)
col  = mix("#e9ebea", "#dcdedd", soft)
col  = mix(mix(col, "#5a6f9c", (ink * 0.7 + 0.35 * wipe.smoothstep(0.5, 0.8)) * ghosts), "#b06a6a", red * 0.6 * ghosts)
material(relief=0.0004, tile_size=0.8, base=surface(albedo=col, roughness=0.12 + 0.12 * wipe, height=0.5 + 0.2 * soft))
