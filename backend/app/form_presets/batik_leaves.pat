# Batik cotton, 60 cm across: leaves kept white by wax on indigo, crackle where the wax broke, dyed twice
crackle = 0.5      # veins of dye in the wax
l1   = scatter(count=52, shape="leaf", size=0.085, scale=(0.6, 1), aspect=0.5, evenness=0.8, profile="flat", rough=0.25, seed=1)
l2   = scatter(count=70, shape="leaf", size=0.075, scale=(0.6, 1), aspect=0.5, evenness=0.7, profile="flat", rough=0.25, seed=2)
rib  = (0.05 - abs(l1.uv.y)).smoothstep(0, 0.03)
on1, on2 = l1.height.smoothstep(0.1, 0.2), l2.height.smoothstep(0.1, 0.2)
net  = fractures(mode="network", scale=16, width=0.0026, width_var=0.9, wiggle=0.6, branches=0.9, seed=3).depth
soft = fbm(freq=7, octaves=8, gain=0.68, seed=4)
yarn = fbm(freq=128, octaves=4, gain=1.0, seed=5)
w    = weave(count=500, width=1.0, rough=0.5, fibres=6, hairs=0.1, seed=6)
dye  = mix("#14254e", "#2c4c8c", soft)
mid  = mix("#4f7cb5", "#7fa6d0", soft)
white = mix("#dcdccf", "#f3f0e3", yarn)
col  = mix(mix(dye, mid, on2), mix(white, mid, rib), on1)
col  = mix(col, "#243f78", net.smoothstep(0.15, 0.6) * max(on1, 0.6 * on2) * crackle * 1.4)
material(relief=0.003, tile_size=0.6, base=surface(albedo=col * (0.75 + 0.25 * w.tone + 0.2 * yarn), roughness=0.86, height=0.3 * w.height + 0.5 * soft))
