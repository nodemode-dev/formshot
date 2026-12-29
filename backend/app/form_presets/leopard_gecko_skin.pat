# Leopard gecko skin, 5 cm across: beaded yellow skin with taller warts and scattered black freckles, lavender between bands
warts = 0.6        # height of the larger warts
bead = worley(scale=44, jitter=0.7, bend=0.15, seed=1301)
wart = scatter(count=150, evenness=0.8, size=0.021, scale=(0.7, 1), value=(0.8, 1), profile="cone", softness=1, seed=1302)
r    = tile_random(bead.id, seed=1303).value
q    = tile_random(wart.id, seed=1304).value
dome = (1 - 2.4 * bead.f1 * bead.f1).clamp().pow(0.5)
band = warp(waves(shape="sine", freq=(0, 2)), amount=0.06, freq=3, octaves=3, seed=1305)
ink  = fbm(freq=9, octaves=3, gain=0.5, seed=1306) + 0.1 * (r - 0.5) + 0.07 * (q - 0.5)
yel  = mix("#d9a92e", "#f0d468", 0.5 * r + 0.5 * dome)
lav  = mix("#b39aa0", "#dcc9c4", 0.5 * r + 0.5 * dome)
col  = mix(yel, lav, band.smoothstep(0.55, 0.75) * 0.8)
col  = mix(col, "#33292c", (ink - 0.555).smoothstep(0, 0.02))
col  = mix(col, "#f0e6c2", wart.height.smoothstep(0.55, 0.9) * 0.6) * (0.55 + 0.5 * dome)
material(relief=0.03, tile_size=0.05, base=surface(albedo=col, roughness=0.62 - 0.1 * dome, height=0.35 * dome * (1 - wart.height.smoothstep(0, 0.4)) + (0.3 + 0.7 * warts) * wart.height))
