# Zebra marble, 1.2 m across: bold black and white stripes on the slant, broken off and forked like a zebra coat

black = 0.5        # share of black
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=581) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=582) - 0.5)
a = warp(waves(shape="sine", freq=(5, 7)), by=flow, amount=0.13)
b = warp(waves(shape="sine", freq=(6, 6), phase=0.3), by=flow, amount=0.13)
some = fbm(freq=2, octaves=4, seed=583).smoothstep(0.42, 0.58)
s = mix(a, b, some)
rough_ = fbm(freq=24, octaves=6, gain=0.7, seed=584) - 0.5
d = fine_detail(size=0.015, specks=0.35, pits=0.05, seed=585)
on = (s + 0.35 * rough_ - 1 + 0.98 * black).smoothstep(-0.03, 0.05)
haze = (s + 0.3 * rough_ - 0.78 + 0.98 * black).smoothstep(0, 0.4)
hair = warp(aniso_noise(scale=(4, 80), octaves=3, seed=586), by=flow, amount=0.2)
white = mix("#d5d2cb", "#efece5", d.tint)
stone = mix(mix(white, "#a9a7a3", 0.55 * haze), mix("#26262a", "#47474b", 0.6 * hair), on) * (0.68 + 0.64 * d.tone)
material(relief=0.0005, tile_size=1.2, base=surface(albedo=stone, roughness=0.1 + 0.1 * d.tone, height=0.5 + 0.1 * d.height))
