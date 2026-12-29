# Sanded layers of car paint, 10 cm across: hundreds of old coats from a spray booth cut and polished, bands of every colour winding like agate
bands = 14         # coats cut through (8 to 24)
hill = warp(fbm(freq=2, octaves=3, gain=0.45, seed=255), amount=0.09, freq=3, octaves=2, seed=262).auto_levels()
drop = scatter(count=16, size=0.11, scale=(0.3, 1), softness=1, evenness=0.6, seed=269)
f    = (hill + 0.35 * drop.height) * bands
wob  = f + 0.16 * fbm(freq=14, octaves=3, gain=0.5, seed=276)
lay  = wob - wob.fract()
who  = (lay * 0.618).fract()
col  = ramp(who, [(0, "#c8322c"), (0.09, "#eee8d8"), (0.2, "#1f6fae"), (0.3, "#f0b429"), (0.4, "#2b2b30"), (0.5, "#4aa58b"), (0.6, "#e5743a"), (0.7, "#8a94a0"), (0.79, "#7b2f63"), (0.88, "#a9cfe0"), (0.95, "#2f5d3a")], interpolation="constant")
seam = (0.08 - wob.fract()).smoothstep(0, 0.05)
flake = white_noise(cells=512, seed=283)
hair = scratches(count=400, length=(0.01, 0.08), width=0.0005, angle_spread=180, curve=0.3, seed=290)
material(relief=0.001, tile_size=0.1, base=surface(albedo=mix(col, "#f0eee8", 0.25 * seam) * (0.93 + 0.12 * flake), metallic=0, roughness=0.08 + 0.12 * hair + 0.03 * who, height=0.5 + 0.06 * seam - 0.1 * hair))
