# Galleted sandstone wall, 1.4 m across: squared sandstone with rows of dark ironstone chips pushed into every wet joint like stitches
grime = 0.35       # weather
show = 0.7         # how far the chips stand out
m    = ashlar(count=(4, 7), course_var=0.3, length_var=0.45, gap=0, bevel=0, seed=721)
s    = stone_faces(id=m.id, size=0.05, seed=722, joint=0.028, broken=0.35, ragged=0.5, proud=0.45, layered=0.2, worn=0.2)
j    = fill_joints(s.height, id=s.id, size=0.05, seed=723, fill=0.62, smear=0.15, shrunk=0.1)
d    = fine_detail(id=s.piece, size=0.03, specks=0.45, pits=0.35, seed=724)
rock = palette(id=s.piece, colors=[(0, "#a48a62"), (0.333, "#b89d73"), (0.667, "#8f7a5a"), (1, "#c3ab80")], size=0.12, seed=725) * (0.5 + 0.6 * s.tone + 0.4 * d.tone) * (0.85 + 0.3 * tile_random(s.piece, seed=726).value)
rock = mix(rock, "#2c2824", 0.5 * s.holes)
bed  = "#c4b495" * (0.5 + j.tone)
wall = mix(bed, mix(rock, bed, 0.5 * j.film), j.stone)
gap  = (1 - j.stone).blur(0.004).smoothstep(0.45, 0.75)
p    = scatter(density=gap, count=2600, shape="square", size=0.0085, scale=(0.6, 1), evenness=0.8, angle_spread=70, profile="flat", outline="natural", seed=727)
on   = p.height.smoothstep(0.1, 0.3)
wall = mix(wall, ramp(tile_random(p.id, seed=728), [(0, "#33302e"), (0.6, "#4d4038"), (1, "#6a4a38")]) * (0.6 + 0.8 * d.tone), on)
wall = wall * mix("#ffffff", "#8f8a7c", fbm(freq=3, octaves=9, gain=0.63, seed=729).levels(0.42, 0.75) * grime)
material(relief=0.05, tile_size=1.4, base=surface(albedo=wall, roughness=mix(0.94, 0.85, j.stone), height=j.height + (0.06 + 0.2 * show) * on))
