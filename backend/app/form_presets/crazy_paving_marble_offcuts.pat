# Marble offcut paving, 1.6 m across: broken slabs of red, white, green and black marble fitted like a puzzle in cement and ground smooth, 1950s terrace
polish = 0.6       # polish
grime = 0.3        # wear and dirt
@pixel(units=8, out="e id")
def lay(x, y):
    d, who = cells(x, y, 1.05, 23)
    d2, w2 = cells(x + 0.35, y, 0.5, 29)
    if who > 0.70:
        return min(d, d2), 5000 + floor(w2 * 4000)
    return d, 1 + floor(who * 4999)
w    = lay()
own  = tile_random(w.id, seed=2111).value
o2   = tile_random(w.id, seed=2112).value
v1   = warp(fbm(freq=5, octaves=6, gain=0.55, mode="ridged", seed=2113), amount=0.08, freq=5, octaves=3, seed=2114)
v2   = warp(fbm(freq=9, octaves=6, gain=0.6, mode="ridged", seed=2115), amount=0.05, freq=7, octaves=3, seed=2116)
vein = mix(v1, v2, (o2 - 0.5).smoothstep(0, 0.01)).smoothstep(0.62, 0.86)
soft = fbm(freq=8, octaves=9, gain=0.68, seed=2117)
d    = fine_detail(id=w.id, size=0.03, specks=0.3, pits=0.15, seed=2118)
bas  = ramp(own, [(0, "#d9d3c6"), (0.28, "#8a4336"), (0.42, "#c9a888"), (0.56, "#4b5e50"), (0.68, "#34353a"), (0.78, "#e0dbd0"), (0.92, "#b98a5a")], interpolation="constant")
vc   = ramp(own, [(0, "#8d9094"), (0.28, "#d9b9a6"), (0.42, "#93694c"), (0.56, "#b9c9b9"), (0.68, "#cfcbc2"), (0.78, "#b59a78"), (0.92, "#e6d3ae")], interpolation="constant")
rock = mix(bas * (0.75 + 0.5 * soft), vc, 0.75 * vein) * (0.7 + 0.6 * d.tone)
on   = (w.e + 0.02 * (fbm(freq=60, octaves=4, seed=2119) - 0.5)).smoothstep(0.045, 0.06)
cem  = mix("#8b857a", "#a7a094", d.tint) * (0.5 + d.tone)
wall = mix(cem, rock, on)
wall = mix(wall, "#6b6254", grime * 0.6 * soft.smoothstep(0.5, 0.75))
material(relief=0.003, tile_size=1.6, base=surface(albedo=wall, roughness=mix(0.9, 0.55 - 0.42 * polish + 0.3 * grime * soft, on), height=mix(0.35 + 0.15 * d.height, 0.8 + 0.08 * o2 + 0.02 * d.height, on)))
