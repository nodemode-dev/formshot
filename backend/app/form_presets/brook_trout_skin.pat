# Brook trout skin, 15 cm across: olive back written with pale worm lines, ruby dots in sky blue halos, minute scales
halo = 0.8         # strength of the coloured dots
tiny = worley(scale=100, jitter=0.5, bend=0.1, seed=1461)
z    = warp(fbm(freq=8, octaves=2, gain=0.35, seed=1462), amount=0.02, freq=6, seed=1463)
worm = (0.05 - abs(z - 0.52)).smoothstep(0, 0.02)
spot = scatter(count=26, evenness=0.8, size=0.045, scale=(0.7, 1), value=(1, 1), profile="cone", softness=1, seed=1464).height
soft = fbm(freq=3, octaves=5, gain=0.55, seed=1465)
back = mix("#46532f", "#6f7238", soft.smoothstep(0.25, 0.7))
free = 1 - spot.smoothstep(0.02, 0.15)
col  = mix(back, "#cfc98a", worm * free * 0.9)
col  = mix(col, "#5f96b8", spot.smoothstep(0.04, 0.2) * halo)
col  = mix(col, "#c93a2a", spot.smoothstep(0.45, 0.55) * halo)
dome = (1 - tiny.f1).clamp()
col  = col * (0.72 + 0.42 * dome)
material(relief=0.004, tile_size=0.15, base=surface(albedo=col, roughness=0.2 + 0.16 * (1 - dome) + 0.08 * soft, height=0.5 * dome + 0.3 * soft))
