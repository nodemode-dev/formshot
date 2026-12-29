# Vein-cut travertine, 1.2 m across: straight cream and tan beds, rows of open holes that follow them
holes = 0.5        # open holes along the beds
beds  = aniso_noise(scale=(2, 34), octaves=6, gain=0.62, seed=1)
wobble = warp(beds, amount=0.012, freq=5, octaves=4, seed=2)
d     = fine_detail(size=0.02, specks=0.4, pits=0.2, seed=3)
where = aniso_noise(scale=(3, 18), octaves=3, gain=0.6, seed=4).smoothstep(0.62 - 0.2 * holes, 0.8)
open_ = colonies(density=where, size=0.022, stretch=4, direction="x", amount=0.16 * holes + 0.04, edge=0.7, lobes=0.6, follow=1, seed=5)
cream = ramp(wobble, [(0.2, "#a88d6b"), (0.42, "#c9b28f"), (0.6, "#dccbad"), (0.8, "#eadfca")]) * (0.62 + 0.76 * d.tone)
material(relief=0.006, tile_size=1.2, base=surface(albedo=mix(cream, "#6f583f", open_.mask * (0.5 + 0.5 * open_.radial)),
    roughness=0.42 + 0.15 * d.tone + 0.35 * open_.mask, height=0.9 + 0.03 * wobble + 0.04 * d.height - 0.7 * open_.height))
