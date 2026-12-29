# Frost-spalled brick wall, 95 cm across: faces blown off by frost, crumbling orange hearts, raised rims of hard mortar and a bloom of salt
frost = 0.45       # share of the faces that have come off
b    = bricks(id=None, size=0.08333, joint=0.0055, variety=0.6, chips=0.7, pits=0.2, recess=0.3, hollow=0.35, smear=0.08, aged=0.7, count=(4, 12), bond="common", spalled=0.8, seed=531)
own  = tile_random(b.piece, seed=532)
clay = ramp(own, [(0, "#824e40"), (0.333, "#915b4a"), (0.667, "#754439"), (1, "#9c6d5a")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#b3a994" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
gone = peel_off(b.height, id=b.piece, amount=frost, size=0.09, rough=0.9, edges=0.4, curl=0, seed=533)
k    = gone.gone * b.brick
d    = fine_detail(id=b.piece, size=0.02, specks=0.6, pits=0.6, seed=534)
body = mix("#b3613c", "#d09168", d.tone)
wall = mix(wall, body * (0.6 + 0.8 * d.tint), k)
salt = colonies(density=k.blur(0.01), size=0.03, amount=0.5, porosity=0.5, feather=0.5, seed=535).mask
wall = mix(wall, "#ddd8cc", 0.6 * salt)
material(relief=0.08333, tile_size=0.95, base=surface(albedo=wall, roughness=mix(0.92, 0.85, b.brick), height=b.height - 0.55 * k + 0.4 * k * d.height))
