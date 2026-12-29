# Pegboard, 60 cm across: brown pressed fibre sheet with rows of punched holes for workshop hooks, scuffed smooth face
scuffs= 0.4  # scuffs and pencil marks
oil   = 0.3  # oily finger marks
@pixel(units=16, out="hole rim")
def peg(x, y):
    d = hypot(x - floor(x) - 0.5, y - floor(y) - 0.5) + 0.006 * noise(x, y, 0.08, 0.08, 97)
    return smoothstep(d, 0.135, 0.115), smoothstep(d, 0.2, 0.13)
h_   = peg()
felt = scratches(count=5000, length=(0.004, 0.02), width=0.0007, angle_spread=360, curve=0.7, seed=16)
d    = fine_detail(size=0.02, specks=0.5, pits=0.1, seed=8930)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=6660)
mark = scratches(count=int(200 * scuffs + 1), length=(0.03, 0.25), width=0.0015, angle_spread=360, curve=0.2, breakup=0.4, seed=5221)
grime = fbm(freq=6, octaves=7, gain=0.62, seed=4007).smoothstep(0.55, 0.75) * oil
face = mix("#6e4527", "#8d5e38", 0.55 * d.tone + 0.45 * soft) * (0.9 + 0.2 * felt)
face = mix(mix(face, "#b08a62", mark * 0.5), "#3c2617", grime * 0.6)
material(relief=0.006, tile_size=0.6, base=surface(albedo=mix(mix(face, "#a87a50", (h_.rim - h_.hole).clamp() * 0.4 * d.tone), "#1f1713", h_.hole), roughness=0.5 - 0.15 * grime + 0.2 * mark + 0.1 * d.tone + 0.2 * h_.hole, height=0.8 + 0.04 * d.height + 0.03 * felt - 0.75 * h_.hole - 0.05 * mark))
