# Ember dragon hide, 60 cm across: coal black knobbly scales of all sizes with fire showing in the seams, ash dust on the crowns
fire = 0.6         # heat in the seams
flow = vec2(fbm(freq=3, octaves=4, seed=921) - 0.5, fbm(freq=3, octaves=4, seed=922) - 0.5)
a    = worley(scale=7, jitter=0.95, bend=0.2, seed=923)
b    = worley(scale=21, jitter=0.95, bend=0.2, seed=924)
ra   = tile_random(a.id, seed=925).value
big  = (ra - 0.4).smoothstep(0, 0.01) * a.border.smoothstep(0.03, 0.05)
da, db = a.border.smoothstep(0, 0.35).pow(0.6), b.border.smoothstep(0, 0.35).pow(0.6)
edge_ = mix(b.border * 0.34, a.border, big)
dome = mix(0.35 * db, 0.55 + 0.45 * da, big)
rad  = warp(fbm(freq=26, octaves=4, gain=0.6, mode="ridged", seed=926), by=flow, amount=0.05)
d    = fine_detail(size=0.02, specks=0.35, pits=0.5, seed=927)
heat = fbm(freq=3, octaves=4, seed=928).smoothstep(0.35, 0.65)
seam = (0.05 - edge_).smoothstep(0, 0.045) * (0.35 + 0.65 * heat)
ash  = (dome - 0.75 + 0.35 * (d.tone - 0.5)).smoothstep(0, 0.2)
coal = mix("#26231f", "#4a403a", 0.6 * d.tone + 0.4 * tile_random(b.id, seed=929).value)
col  = mix(mix(coal, "#9a8f86", ash * 0.45), "#c8451a", seam * 0.8)
material(relief=0.07, tile_size=0.6, base=surface(albedo=col, roughness=0.5 + 0.25 * d.tone + 0.15 * ash, height=dome - 0.06 * rad + 0.05 * d.height, emissive=ramp(seam, [(0, "#000000"), (0.3, "#8a1604"), (0.7, "#f0560e"), (1, "#ffc04a")]) * fire * 5))
