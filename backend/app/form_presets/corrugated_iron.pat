# Corrugated roofing iron, 1.2 m across: rolled waves, zinc worn to rust along the crests and laps, water lines
rust = 0.45        # how far the zinc has gone
wave = waves(shape="sine", freq=(12, 0))
soft = fbm(freq=4, octaves=9, gain=0.68, seed=1)
run  = aniso_noise(scale=(70, 4), octaves=4, gain=0.65, seed=2)
at   = tiles(count=(1, 1), gap=0, bevel=0, align="edge").uv.y
lap  = (0.05 - abs(at - 0.5)).smoothstep(0, 0.05)
edge = (at - 0.5).smoothstep(0, 0.004) * (0.75 - at).smoothstep(0, 0.24)
gone = (0.55 * soft + 0.3 * run + 0.15 * wave + 0.25 * lap - 0.75 + 0.45 * rust).smoothstep(0, 0.06)
film = (0.55 * soft + 0.3 * run + 0.15 * wave + 0.25 * lap - 0.62 + 0.45 * rust).smoothstep(0, 0.12)
ox   = palette(colors=[(0, "#5a2f1c"), (0.35, "#82452a"), (0.65, "#a8623a"), (1, "#43241a")], size=0.05, speckle=0.4, seed=3)
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=4)
zinc = mix("#a3a8aa", "#c6cacb", 0.6 * d.tone + 0.4 * run)
nail = points([(0.125, 0.5), (0.625, 0.5)], repeat=(3, 1), size=0.008, profile="dome", seed=5)
material(relief=0.026, tile_size=1.2, base=surface(albedo=zinc, metallic=1, roughness=0.42 + 0.14 * d.tone, height=0.75 * wave + 0.12 * edge + 0.03 * d.height + 0.2 * nail.height), layers=[
    layer("dull zinc", surface(albedo=mix("#8d8a83", "#a59e92", d.tone), metallic=0, roughness=0.8), mask=film.threshold(0.5)),
    layer("rust", surface(albedo=ox * (0.5 + d.tone), metallic=0, roughness=0.92), mask=gone, height=add(thickness=0.03))])
