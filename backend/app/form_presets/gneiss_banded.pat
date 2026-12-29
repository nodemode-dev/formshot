# Banded gneiss, 1.2 m across: streaky bands of white feldspar and black mica pressed flat, pinched and swelling

contrast = 0.7     # black against white bands
push = 0.4         # how far the bands bend
broad = aniso_noise(scale=(2, 11), octaves=3, gain=0.55, seed=111)
thin  = aniso_noise(scale=(5, 58), octaves=4, gain=0.7, seed=112)
flow = vec2(0.5 * (fbm(freq=2, octaves=4, seed=113) - 0.5), fbm(freq=2, octaves=5, gain=0.45, seed=114) - 0.5)
band = warp(broad, by=flow, amount=0.05 + 0.35 * push)
lean = warp(thin, by=flow, amount=0.05 + 0.35 * push)
grit = worley(scale=150, stretch=3, along="x", bend=0.6, seed=115)
one = tile_random(grit.id, seed=116).value
d = fine_detail(size=0.015, specks=0.5, pits=0.12, seed=117)
where = (0.75 * band + 0.45 * lean + 0.16 * one - 0.68).smoothstep(-0.05, 0.07)
pale = ramp(one, [(0, "#cfc6b9"), (0.4, "#e2dbd0"), (0.7, "#b7aca0"), (0.9, "#c79f8a")], interpolation="constant")
black = ramp(one, [(0, "#2a2a2c"), (0.5, "#3f3e3f"), (0.8, "#6d6862")], interpolation="constant")
stone = mix(pale, mix("#8b857d", black, contrast), where) * (0.6 + 0.8 * d.tone)
material(relief=0.001, tile_size=1.2, base=surface(albedo=stone, roughness=0.32 + 0.14 * d.tone + 0.1 * where, height=0.5 + 0.14 * d.height - 0.06 * where))
