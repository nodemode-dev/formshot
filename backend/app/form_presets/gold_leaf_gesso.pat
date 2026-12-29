# Gold leaf over red clay, 60 cm across: square leaves that overlap, torn at the seams, burnished high, rubbed to the red
rubbed = 0.35      # how much leaf has rubbed away
t    = tiles(count=(5, 5), gap=0, bevel=0, row_jitter=0.3, seed=1)
r, s = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
rim  = min(min(t.uv.x, 1 - t.uv.x), min(t.uv.y, 1 - t.uv.y))
tear = fbm(freq=22, octaves=7, gain=0.7, seed=4)
crack = fractures(mode="network", scale=12, width=0.0016, wiggle=0.4, branches=0.5, seed=5).depth
soft = fbm(freq=5, octaves=9, gain=0.7, seed=6)
hill = fbm(freq=8, octaves=4, gain=0.5, seed=7)
off  = max((soft + 0.25 * hill - 0.92 + 0.42 * rubbed).smoothstep(0, 0.03), (0.035 * tear - rim + 0.006).smoothstep(0, 0.004) * tear.smoothstep(0.5, 0.56))
off  = max(off, crack.smoothstep(0.3, 0.6) * 0.8)
lap  = (0.07 - rim).smoothstep(0, 0.01)
wrin = fbm(freq=40, octaves=5, gain=0.7, mode="ridged", seed=8)
gold = mix("#d3a24a", "#f2d08a", 0.4 * r + 0.35 * wrin + 0.25 * lap)
clay = mix("#6e2418", "#9a4430", tear)
bare = off.threshold(0.5)
material(relief=0.003, tile_size=0.6, base=surface(albedo=mix(gold, clay, bare), metallic=1 - bare, roughness=mix(0.2 + 0.18 * wrin + 0.1 * s, 0.72, bare), height=0.45 * hill + 0.1 * wrin + 0.06 * lap + 0.08 * (1 - bare) - 0.12 * crack))
