# Cartoon sand, 2 m across: flat yellow with soft ripples and dots
dashes = 0.5       # little marks
n1   = fbm(freq=4, octaves=2, gain=0.4, seed=1)
n2   = fbm(freq=9, octaves=2, gain=0.4, seed=2)
tone = 0.6 * n1 + 0.4 * n2
s    = scatter(count=int(220 * dashes) + 4, shape="disc", size=0.008, scale=(0.5, 1), profile="flat", seed=3)
col  = mix("#d9b25e", "#e8c676", tone.smoothstep(0.46, 0.5))
col  = mix(col, "#f2d892", tone.smoothstep(0.6, 0.63))
col  = mix(col, "#f2d892", s.height.smoothstep(0.2, 0.4))
material(relief=0.02, tile_size=2, base=surface(albedo=col, roughness=0.85, height=0.5 * tone + 0.15 * s.height))
