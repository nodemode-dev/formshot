# Fior di Pesco marble, 1.5 m across: peach blossom marble: soft clouds of rose, lilac and white with purple smoke and grey-green shade

blossom = 0.6      # strength of the rose
flow = vec2(fbm(freq=2, octaves=7, gain=0.58, seed=1101) - 0.5, fbm(freq=2, octaves=7, gain=0.58, seed=1102) - 0.5)
a = warp(fbm(freq=3, octaves=6, gain=0.5, mode="billow", seed=1103), by=flow, amount=0.35).auto_levels()
b = warp(fbm(freq=3, octaves=6, gain=0.5, mode="turbulence", seed=1104), by=flow, amount=0.35).auto_levels()
c = warp(fbm(freq=6, octaves=8, gain=0.6, mode="ridged", seed=1105), by=flow, amount=0.2)
d = fine_detail(size=0.02, specks=0.35, pits=0.05, seed=1106)
rose = ramp(a, [(0.1, "#8d5a6b"), (0.3, "#bd8590"), (0.5, "#dcb2ac"), (0.7, "#eedfd6"), (0.95, "#d9b9b4")])
grey = ramp(a, [(0.1, "#8b8c8a"), (0.5, "#cfcac3"), (0.9, "#ece8e1")])
stone = mix(grey, rose, blossom + 0.4 * (a - 0.5))
stone = mix(stone, "#7c8576", 0.6 * b.smoothstep(0.5, 0.9))
stone = mix(stone, "#5d3148", 0.8 * c.smoothstep(0.72, 0.97) * (1 - a)) * (0.7 + 0.6 * d.tone)
material(relief=0.0005, tile_size=1.5, base=surface(albedo=stone, roughness=0.12 + 0.1 * d.tone, height=0.5 + 0.1 * d.height))
