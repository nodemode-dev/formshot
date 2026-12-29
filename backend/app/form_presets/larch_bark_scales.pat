# Larch bark, 40 cm across: thick bark that sheds round papery scales, rose and violet-brown where they have just dropped off

fresh = 0.5        # rose-coloured fresh places
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
a    = broken_plates(size=0.13, smallest=0.02, stretch=1.3, angle=250, stray=0.6, tilt=0.7, amount=1, small=0.6, ragged=0.45, worn=0.2, scars=0.4, seed=451)
w    = worley(scale=6, stretch=2, along="y", bend=0.7, seed=452)
gap  = w.border.smoothstep(0.02, 0.26)
r    = tile_random(a.id, seed=453).value
d    = fine_detail(id=a.id, size=0.03, specks=0.3, pits=0.2, cracks=0.3, seed=454)
old  = palette(id=a.id, colors=[(0, "#857768"), (0.4, "#9b8d7c"), (0.75, "#6f6054"), (1, "#aea08c")], size=0.05, seed=455)
new  = mix("#96685c", "#b98d80", d.tint)
bark = mix(old, new, max((r + 0.5 * (fresh - 0.5)).smoothstep(0.62, 0.66), a.scar * fresh)) * (0.45 + 0.9 * d.tone)
bark = mix(bark, "#5a3a33", a.lip * 0.35)
h    = 0.55 * gap + 0.5 * a.height
material(relief=0.035 * (0.5 + depth), tile_size=0.4, base=surface(albedo=mix("#38241e", bark, gap.smoothstep(0.0, 0.5)), roughness=0.84, height=h + 0.04 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
