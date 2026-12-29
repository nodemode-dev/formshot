# Axolotl skin, 4 cm across: milky pink translucent skin, fine blushing veins, gold flecks, soft side grooves
blush = 0.5        # colour of the veins
vein = fractures(mode="network", scale=6, width=0.011, width_var=0.8, wiggle=1, branches=1, reach=0.2, rough=0.05, seed=1671).depth.blur(0.0025)
fine_v = fractures(mode="network", scale=16, width=0.006, width_var=0.6, wiggle=1, branches=1, reach=0.08, rough=0.05, seed=1672).depth.blur(0.0015)
rib  = warp(waves(shape="sine", freq=(3, 0)), amount=0.04, freq=2, octaves=2, seed=1673)
soft = fbm(freq=4, octaves=5, gain=0.55, seed=1674)
fine = fbm(freq=70, octaves=5, gain=0.8, seed=1675)
fleck = scatter(count=300, size=0.0065, scale=(0.3, 1), outline="natural", softness=0.4, seed=1676).height
col  = mix("#e8b8b0", "#f0dcd2", 0.6 * soft + 0.35 * fine)
dusk = scatter(count=420, size=0.007, scale=(0.3, 1), outline="natural", softness=0.5, seed=1677).height * soft.smoothstep(0.45, 0.65)
col  = mix(col, "#c4525c", ((1.6 * vein + fine_v).clamp() * blush + 0.5 * blush * (1 - rib).smoothstep(0.6, 1)).clamp())
col  = mix(col, "#7d6a70", dusk * 0.7)
col  = mix(col, "#e0b84f", fleck.smoothstep(0.3, 0.7) * 0.8)
material(relief=0.03, tile_size=0.04, base=surface(albedo=col, roughness=0.16 + 0.12 * fine, height=0.65 * rib.pow(0.4) + 0.12 * soft + 0.05 * vein + 0.02 * fine))
