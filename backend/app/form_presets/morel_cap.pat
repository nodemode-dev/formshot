# Morel cap, 8 cm across: a honeycomb of deep crooked pits with wavy blade-like ridges, tan on the crests and brown in the hollows

ash  = 0.3         # darker crests
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
flow = vec2(fbm(freq=5, octaves=4, gain=0.6, seed=4321) - 0.5, fbm(freq=5, octaves=4, gain=0.6, seed=4322) - 0.5)
a    = worley(scale=8, stretch=2, along="y", bend=0.25, seed=4323)
b    = worley(scale=15, stretch=1, bend=0.4, seed=4324)
wa   = warp((0.24 - a.border).smoothstep(0, 0.2), by=flow, amount=0.09)
wb   = warp((0.18 - b.border).smoothstep(0, 0.15), by=flow, amount=0.09)
rid  = max(wa, 0.6 * wb)
wr   = fbm(freq=34, octaves=5, gain=0.72, seed=4325)
d    = fine_detail(size=0.03, specks=0.35, pits=0.4, seed=4326)
soft = fbm(freq=4, octaves=5, seed=4327)
pit  = mix("#6b4c30", "#94704a", 0.5 * soft + 0.5 * wr)
crest = mix(mix("#c2a071", "#e0c79c", wr), "#5b4632", ash * soft.smoothstep(0.35, 0.65))
material(relief=0.055 * (0.5 + depth), tile_size=0.08, base=surface(albedo=mix(pit * (0.45 + 0.6 * rid), crest, rid.smoothstep(0.45, 0.9)) * (0.7 + 0.5 * d.tone), roughness=0.72, height=rid * (0.85 + 0.2 * wr) + 0.1 * soft * (1 - rid) + 0.04 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
