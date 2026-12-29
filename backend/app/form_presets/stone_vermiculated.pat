# Vermiculated stone, 60 cm across: palace stone carved as if eaten by worms: winding sunk tracks with smooth raised ridges and pecked floors

wide = 0.5         # width of the sunk tracks
hill = warp(fbm(freq=4, octaves=1, seed=1331), amount=0.03, freq=6, octaves=2, seed=1332)
hill2 = fbm(freq=5, octaves=1, seed=1333)
band = abs(fract(hill * 5 + 1.4 * hill2) - 0.5) * 2
worm = (band - 0.62 + 0.4 * wide).smoothstep(0, 0.22)
floor_ = 1 - worm
peck = worley(scale=80, seed=1335)
pits_ = (0.45 - peck.f1).smoothstep(0, 0.3) * floor_
d = fine_detail(size=0.02, specks=0.5, pits=0.12, seed=1336)
rock_ = palette(colors=[(0, "#c4ad84"), (0.45, "#d2bf99"), (0.75, "#b39a70"), (0.93, "#a98a62")], size=0.2, seed=1337) * (0.58 + 0.84 * d.tone)
stone = mix(rock_, "#7b6748", floor_ * (0.3 + 0.35 * pits_))
material(relief=0.03, tile_size=0.6, base=surface(albedo=stone, roughness=0.78 + 0.12 * d.tone, height=0.15 + 0.7 * worm + 0.06 * d.height - 0.1 * pits_))
