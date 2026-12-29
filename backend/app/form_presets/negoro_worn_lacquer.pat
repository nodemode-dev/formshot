# Negoro lacquer, 50 cm across: temple tray lacquer, red worn through to black in long soft strokes where hands and cloths have passed
worn = 0.5         # how much red has gone
st   = warp(aniso_noise(scale=(4, 30), octaves=5, gain=0.62, seed=746), amount=0.03, freq=3, octaves=3, seed=753).auto_levels()
hand = fbm(freq=3, octaves=4, gain=0.5, seed=760).auto_levels()
brush = aniso_noise(scale=(6, 200), octaves=3, gain=0.75, seed=767)
v    = (0.55 * st + 0.45 * hand + 0.12 * (brush - 0.5) - 0.92 + 0.62 * worn).smoothstep(0, 0.09)
crack = fractures(mode="network", scale=14, width=0.0014, wiggle=0.3, branches=0.4, detail=40, seed=774).depth * (hand - 0.4).smoothstep(0, 0.2)
red  = mix("#8e2a1a", "#b84028", 0.5 * brush + 0.5 * st)
black = mix("#231e1c", "#38302b", brush)
edge = (v * (1 - v) * 4).clamp()
material(relief=0.0015, tile_size=0.5, base=surface(albedo=mix(mix(mix(red, black, v), "#5b231a", edge * 0.6), "#1f1b1a", crack * 0.8), metallic=0, roughness=0.22 + 0.12 * brush - 0.08 * v + 0.2 * crack, height=0.6 - 0.25 * v + 0.12 * brush - 0.15 * crack))
