# Abalone shell, 10 cm across: wild sea-green, violet and rose flames with ink-dark contour lines, polished like glass
lines = 0.7        # strength of the dark contours
flow = vec2(fbm(freq=3, octaves=4, gain=0.5, seed=2301) - 0.5, fbm(freq=3, octaves=4, gain=0.5, seed=2302) - 0.5)
hill = warp(fbm(freq=3, octaves=4, gain=0.45, seed=2303), by=flow, amount=0.22)
lay  = hill * 11
f    = lay.fract()
rr   = fbm(freq=6, octaves=3, gain=0.5, seed=2304)
fire = warp(aniso_noise(scale=(20, 40), octaves=3, gain=0.6, seed=2305), by=flow, amount=0.3)
hue  = ramp((hill * 2.6 + 0.45 * fire + 0.35 * rr).fract(), [(0, "#1f8a8a"), (0.16, "#3fc4a4"), (0.3, "#8fdc9a"), (0.44, "#e6c6b8"), (0.56, "#d987b4"), (0.7, "#7f6ad0"), (0.84, "#2f6fc4"), (1, "#1f8a8a")])
ink  = (0.09 - f).smoothstep(0, 0.09) + 0.4 * (f - 0.92).smoothstep(0, 0.08)
glow = fire.smoothstep(0.35, 0.7)
col  = mix(hue * (0.62 + 0.5 * glow), "#23323f", ink.clamp() * lines)
col  = mix(col, "#e9e6dc", (glow * rr.smoothstep(0.55, 0.7)) * 0.5)
material(relief=0.004, tile_size=0.1, base=surface(albedo=col, roughness=0.07 + 0.08 * (1 - glow), height=0.4 * hill + 0.1 * f))
