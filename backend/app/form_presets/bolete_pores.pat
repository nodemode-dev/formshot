# Bolete pores, 5 cm across: the spongy underside of a bolete, honeycombed with angular yellow tubes that bruise blue where touched

bruise = 0.35      # blue bruises
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
a    = worley(scale=30, bend=0.35, seed=4281)
wall = 1 - a.border.smoothstep(0.03, 0.2)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=4282)
nick = fbm(freq=60, octaves=4, gain=0.75, seed=4283)
deep = a.id
d    = fine_detail(size=0.03, specks=0.35, pits=0.2, seed=4284)
hurt = colonies(size=0.16, levels=2, amount=0.15 + 0.7 * bruise, edge=0.5, feather=0.5, texture="smooth", seed=4285)
lip  = mix(mix("#d3b440", "#e8d57c", soft), "#c2a04a", deep * 0.5)
lip  = mix(lip, mix("#3f5f7a", "#5b7f8c", nick), hurt.mask * 0.85)
pit  = mix("#7a6420", "#4c3a16", deep) 
h    = wall * (0.8 + 0.25 * nick) + 0.3 * (1 - wall) * deep * 0.4
material(relief=0.025 * (0.5 + depth), tile_size=0.05, base=surface(albedo=mix(mix(pit, "#2f3b42", hurt.mask * 0.6), lip, wall.smoothstep(0.1, 0.75)) * (0.75 + 0.45 * d.tone), roughness=0.66, height=0.9 * h + 0.3 * soft), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
