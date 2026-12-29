# Open-cell foam, close up, 1.2 cm across: charcoal polyurethane foam skeleton, round windows between thin struts, layer behind layer
strut = 0.4        # strut thickness
depth = 0.5        # depth of the relief
a    = worley(scale=9, jitter=0.85, seed=622)
b    = worley(scale=12, jitter=0.85, seed=631)
c    = worley(scale=16, jitter=0.9, seed=639)
wa   = 0.05 + 0.09 * strut
ha   = (wa - a.border).smoothstep(0, wa * 0.9)
hb   = (wa - b.border).smoothstep(0, wa * 0.9)
hc   = (wa - c.border).smoothstep(0, wa * 0.9)
top  = max(max(ha.smoothstep(0, 0.1) * 0.62 + 0.36 * ha, hb.smoothstep(0, 0.1) * 0.32 + 0.3 * hb), hc.smoothstep(0, 0.1) * 0.1 + 0.2 * hc)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=650)
material(relief=0.09, tile_size=0.012, base=surface(albedo=ramp(top + 0.1 * fine, [(0.02, "#1f2124"), (0.35, "#383b40"), (0.7, "#5d6167"), (1, "#8d9298")]),
    roughness=0.55 + 0.2 * fine, height=(top) * (0.4 + 1.2 * depth)))
