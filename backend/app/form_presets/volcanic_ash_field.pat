# Volcanic ash, 1.5 m across: soft black-grey powder with rain dimples, red scoria bits half buried, a thin sulphur bloom
sulphur = 0.3      # yellow bloom
soft = fbm(freq=4, octaves=5, gain=0.55, seed=1)
rain = scatter(count=1500, size=0.009, scale=(0.4, 1), softness=1, evenness=0.4, seed=2)
ash  = fbm(freq=128, octaves=5, gain=1.0, seed=3)
sc   = rocks(density=0.13, size=0.05, smallest=0.01, large=0.2, amount=0.5, chunky=0.7, rough=1, rounding=0.3, seed=4)
r    = tile_random(sc.id, seed=5).value
d    = fine_detail(size=0.02, specks=0.35, pits=0.5, seed=6)
sul  = (fbm(freq=5, octaves=9, gain=0.7, seed=7) - 0.72 + 0.3 * sulphur).smoothstep(0, 0.14)
grey = mix("#3b3a3a", "#5e5c5a", 0.4 * soft + 0.6 * ash)
rock = mix("#5a2c22", "#8b4a37", r) * (0.5 + d.tone)
on   = 1 - sc.ground
material(relief=0.03, tile_size=1.5, base=surface(albedo=mix(mix(grey, "#b9a64f", sul * 0.55), rock, on), roughness=0.95, height=max(0.4 * soft + 0.25 - 0.14 * rain.height * (1 - on), 0.95 * sc.height + 0.2 * on) + 0.02 * ash))
