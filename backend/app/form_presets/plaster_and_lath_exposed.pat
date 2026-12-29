# Plaster and lath laid bare, 1.2 m across: old wall opened up, split wooden laths with nails and keys of lime squeezed between, ragged plaster edges round the hole
fallen = 0.5       # how much plaster has come down
dust = 0.4         # lime dust on the laths
f    = fbm(freq=2, octaves=10, gain=0.6, seed=1301)
gone = (f - 0.74 + 0.48 * fallen).smoothstep(0, 0.006)
near = (f - 0.70 + 0.48 * fallen).smoothstep(0, 0.02) * (1 - gone)
b    = planks(count=(2, 18), length_var=0.4, gap=0.011, bevel=0.003, height_var=0.5, wear=0.85, seed=1302)
g    = wood_grain(uv=b.uv, id=b.id, ring_scale=5, fiber_scale=40, splinters=0.8, knots=0.3, checks=0.5, seed=1303)
key  = b.gap * fbm(freq=22, octaves=5, gain=0.6, seed=1304).smoothstep(0.42, 0.56)
nail = tiles(count=(6, 18), gap=0, bevel=0).uv
@pixel(units=1, out="head")
def nails(x, y, u):
    return smoothstep(hypot((u.x - 0.5) / 6, (u.y - 0.5) / 18), 0.0045, 0.0032)
n    = nails(u=nail)
d    = fine_detail(size=0.025, specks=0.5, pits=0.4, cracks=0.3, seed=1305)
crk  = fractures(mode="network", scale=4, width=0.003, wiggle=0.6, branches=0.8, seed=1306).depth
own  = tile_random(b.id, seed=1307).value
wood = mix(ramp(g.grain, ["#5d4630", "#86694a", "#ab8c66"]) * (0.75 + 0.45 * own), "#c9bfa9", dust * fbm(freq=8, octaves=8, gain=0.7, seed=1308).smoothstep(0.4, 0.7) * 0.8)
wood = mix(mix(wood, "#221c16", b.gap), "#b7ab94" * (0.5 + d.tone), key)
wood = mix(wood, "#4a3a30", n)
coat = mix("#c6c2ae", "#dad6c4", fbm(freq=5, octaves=8, gain=0.66, seed=1309)) * (0.6 + 0.8 * d.tone)
coat = mix(mix(coat, "#5e584c", 0.75 * crk), "#a3947a" * (0.5 + d.tone), near)
wall = mix(coat, wood, gone)
material(relief=0.022, tile_size=1.2, base=surface(albedo=wall, roughness=0.92, height=mix(0.95 + 0.06 * d.height - 0.12 * crk - 0.3 * near, 0.25 * b.height + 0.1 * g.height + 0.22 * key + 0.05 * n, gone)))
