# Tilled field, 2 m across: rich brown clods heaped in furrows, straw stubble turned under, crumbs in the hollows
damp = 0.5         # dark and damp
row  = waves(shape="sine", freq=(4, 0)).blur(0.02)
c    = rocks(density=0.55 + 0.45 * row, size=0.075, smallest=0.006, large=0.15, amount=0.95, chunky=0.75, rough=0.8, rounding=0.5, seed=1)
r    = tile_random(c.id, seed=2).value
d    = fine_detail(size=0.02, specks=0.35, pits=0.55, seed=3)
st   = scratches(count=170, length=(0.02, 0.08), width=0.0028, angle_spread=180, curve=0.3, profile="round", seed=4)
soil = palette(id=c.id, colors=[(0, "#4b3323"), (0.4, "#604430"), (0.75, "#76563d"), (1, "#392619")], size=0.08, speckle=0.35, seed=5) * (0.5 + d.tone) * (1.18 - 0.4 * damp)
col  = mix(soil * (0.85 + 0.25 * r), "#b89a65", st.smoothstep(0.3, 0.6) * 0.8)
material(relief=0.075, tile_size=2.0, base=surface(albedo=col, roughness=0.96 - 0.16 * damp * (1 - c.height), height=0.42 * row + 0.55 * c.height + 0.03 * d.height + 0.03 * st))
