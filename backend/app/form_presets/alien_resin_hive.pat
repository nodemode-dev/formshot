# Hive wall, 1.5 m across: wet black resin in tendons and ribs, membranes stretched over hollows, slick highlights
slime = 0.7        # wetness
flow = vec2(fbm(freq=3, octaves=2, gain=0.35, seed=1) - 0.5, fbm(freq=3, octaves=2, gain=0.35, seed=2) - 0.5)
cell = warp(worley(scale=5, bend=0.5, seed=3).border, by=flow, amount=0.14)
cord = (0.16 - cell).smoothstep(0, 0.16)
rib  = warp(waves(shape="sine", freq=(16, 5)), by=flow, amount=0.4)
vein = warp(fbm(freq=6, octaves=2, gain=0.4, mode="ridged", seed=4), by=flow, amount=0.1).smoothstep(0.6, 0.95)
hol  = cell.smoothstep(0.1, 0.5)
fine = fbm(freq=60, octaves=5, gain=0.7, seed=5)
h    = 0.6 * cord.pow(0.6) + 0.18 * rib * (1 - hol) + 0.16 * vein + 0.12 * (1 - hol)
col  = mix("#232a2a", "#4a5348", 0.5 * h + 0.3 * vein + 0.2 * fine)
col  = mix(col, "#6b4a3a", hol * vein * 0.6)
material(relief=0.06, tile_size=1.5, base=surface(albedo=col, roughness=0.4 - 0.32 * slime + 0.16 * fine, height=h + 0.015 * fine))
