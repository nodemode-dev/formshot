# Larimar, 10 cm across: sea-blue stone with a white net like sunlight on shallow water, turquoise deeps and cloudy edges

foam = 0.55        # how much white
bend = vec2(fbm(freq=3, octaves=4, gain=0.5, seed=3121) - 0.5, fbm(freq=3, octaves=4, gain=0.5, seed=3122) - 0.5)
a = worley(scale=6, seed=3123)
b = worley(scale=13, seed=3124)
ea, eb = warp(a.edge, by=bend, amount=0.16), warp(b.edge, by=bend, amount=0.16)
fa, own = warp(a.f1, by=bend, amount=0.16), warp(tile_random(a.id, seed=3125).value, by=bend, amount=0.16)
net = max((1 - ea * 2.6).clamp().pow(2.2), 0.7 * (1 - eb * 2.4).clamp().pow(2.6))
mist = fbm(freq=5, octaves=8, gain=0.62, seed=3126)
d = fine_detail(size=0.015, specks=0.2, pits=0.03, seed=3127)
deep = ((1 - fa) * 0.6 + 0.35 * own + 0.4 * (mist - 0.5)).clamp()
blue = ramp(deep, [(0.15, "#a6d3da"), (0.4, "#64b2c8"), (0.62, "#3a90b5"), (0.88, "#2a6f99")])
stone = mix(blue, "#eef0ec", ((0.4 + 1.1 * foam) * net + 0.5 * (mist - 0.55)).clamp() * 0.95)
silk = warp(aniso_noise(scale=(20, 90), octaves=3, seed=3128), by=bend, amount=0.3)
stone = stone * (0.92 + 0.16 * silk) * (0.84 + 0.32 * d.tone)
material(relief=0.0004, tile_size=0.1, base=surface(albedo=stone, roughness=0.07 + 0.06 * d.tone, height=0.5 + 0.06 * d.height))
