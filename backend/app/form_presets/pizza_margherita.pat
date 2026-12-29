# Pizza margherita, 26 cm across: tomato sauce, melted mozzarella with browned blisters, basil leaves, drops of oil
cheese = 0.5       # how much cheese
depth = 0.5        # depth of the relief
soft = fbm(freq=6, octaves=6, gain=0.62, seed=469)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=480)
m    = colonies(size=0.2, amount=0.3 + 0.55 * cheese, levels=2, edge=0.15, lobes=0.4, rough=0.05, seed=487)
puddle = m.mask.blur(0.006)
bl   = scatter(density=puddle.smoothstep(0.6, 1), count=170, size=0.024, scale=(0.2, 1), softness=1, outline="natural", rough=0.4, seed=496)
brown = (bl.height * (0.5 + fine) - 0.35).smoothstep(0, 0.35)
lea  = scatter(count=17, shape="leaf", size=0.1, scale=(0.55, 1), aspect=0.55, evenness=0.6, value=(0.7, 1), rough=0.3, seed=504)
on   = lea.height.smoothstep(0.05, 0.2)
vein = abs(lea.uv.y).smoothstep(0.08, 0.0)
bits = worley(scale=40, bend=0.8, seed=515)
sauce = ramp(0.4 * soft + 0.35 * bits.f1 + 0.25 * fine, [(0.15, "#8e1c10"), (0.5, "#bd321a"), (0.9, "#dc6235")])
moz  = mix(mix("#ecd9a6", "#f0ead6", 0.5 * soft + 0.5 * fine), "#a45a20", brown)
green = mix("#2f5a24", "#5d8a3a", 0.5 * soft + 0.5 * vein)
oil  = (0.5 * soft + 0.5 * fbm(freq=14, octaves=2, seed=522) - 0.5).smoothstep(0, 0.1)
material(relief=0.03, tile_size=0.26, base=surface(albedo=mix(mix(sauce, moz, puddle), green, on),
    roughness=mix(mix(0.36, 0.42, puddle) - 0.24 * oil, 0.4, on), height=(0.3 + 0.16 * bits.f1 * (1 - puddle) + 0.28 * puddle + 0.12 * bl.height + on * (0.2 + 0.2 * lea.height - 0.06 * vein)) * (0.4 + 1.2 * depth)))
