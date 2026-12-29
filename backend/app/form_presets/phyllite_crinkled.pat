# Phyllite, 40 cm across: silky grey-green slate crinkled into fine even pleats, crossed by kink bands

pleats = 26        # pleats across the piece (12 to 40)
kinks = 0.5        # how strong the kink bands are
swing = fbm(freq=2, octaves=4, gain=0.45, seed=181) - 0.5
kink = fract(gradient(freq=(1, 2), phase=0.2) * 2 + 0.5 * swing)
side = (kink.smoothstep(0.1, 0.16) * (1 - kink.smoothstep(0.34, 0.4))) * kinks
bend = vec2(swing, fbm(freq=3, octaves=3, seed=182) - 0.5)
fold = 0.5 + 0.5 * sin(6.2832 * pleats * (gradient(freq=(1, 0)) * 0.5 + 0.13 * swing + 0.035 * side))
rib = fold.pow(1.5)
fine = warp(aniso_noise(scale=(160, 6), octaves=3, gain=0.6, seed=183), by=bend, amount=0.12)
d = fine_detail(size=0.02, specks=0.35, pits=0.08, seed=184)
silk = palette(colors=[(0, "#6d756f"), (0.4, "#7f8680"), (0.7, "#5b625f"), (0.9, "#938a78")], size=0.2, blend=0.7, seed=185)
stone = silk * (0.45 + 0.5 * rib + 0.3 * fine + 0.35 * d.tone) * (1 - 0.25 * side)
material(relief=0.012, tile_size=0.4, base=surface(albedo=stone, roughness=0.34 + 0.2 * d.tone - 0.12 * rib, height=0.4 + 0.32 * rib + 0.12 * fine + 0.06 * d.height + 0.3 * side))
