# Sooty chimney brick, 1.1 m across: yellow stock brick blackened by a century of coal smoke, washed pale in runs below every joint
smoke = 0.6        # how black the wall is
b    = bricks(id=None, size=0.07143, joint=0.0055, variety=0.6, chips=0.4, pits=0.2, recess=0.3, hollow=0.35, smear=0.08, aged=0.6, count=(5, 14), bond="english", worn=0.25, seed=521)
own  = tile_random(b.piece, seed=522)
clay = ramp(own, [(0, "#a28d66"), (0.333, "#b29c74"), (0.667, "#937a56"), (1, "#856b51")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#675e4e" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
rise = fbm(freq=3, octaves=9, gain=0.62, seed=518)
wash = warp(aniso_noise(scale=(46, 3), octaves=5, gain=0.65, seed=519), amount=0.012, freq=6, seed=525)
cake = (0.9 * rise + 0.35 * tile_random(b.piece, seed=526).value + 0.35 * (1 - wash) - 1.05 + 0.85 * smoke).smoothstep(0, 0.45)
wall = mix(wall, mix("#262422", "#3b3733", b.tone), 0.93 * cake)
material(relief=0.07143, tile_size=1.1, base=surface(albedo=wall, roughness=mix(0.9, 0.97, cake), height=b.height + 0.1 * cake * b.speck))
