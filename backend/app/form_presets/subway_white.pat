# White bevelled metro tiles, 90 cm across: running bond, a wide flat cut round every tile, soap film and a grey joint
film  = 0.3        # dull soap film on the glaze
t     = tiles(count=(6, 12), row_offset=0.5, gap=0.003, bevel=0.022, height_var=0.04, seed=1)
r     = tile_random(t.id, seed=2).value
soft  = fbm(freq=5, octaves=6, gain=0.62, seed=3)
drops = scatter(count=900, size=0.006, scale=(0.3, 1), evenness=0.2, softness=1, seed=4)
face  = t.height.smoothstep(0.02, 0.08)
dull  = (soft.smoothstep(0.4, 0.7) + 0.5 * drops.height) * film
white = mix("#dfe1de", "#f0efe9", 0.5 * r + 0.5 * soft)
joint = mix("#77746e", "#a19d95", fbm(freq=120, octaves=4, gain=0.85, seed=5))
material(relief=0.011, tile_size=0.9, base=surface(
    albedo=mix(joint, white, face), roughness=mix(0.88, 0.09 + 0.05 * r + 0.55 * dull, face),
    height=t.height + 0.012 * fbm(freq=9, octaves=3, seed=6) * face))
