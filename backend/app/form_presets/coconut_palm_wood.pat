# Coconut palm timber, 20 cm across: cross-cut red-brown bundles peppered through pale flesh, crowded on one side, sparse on the other
dots  = 0.55  # how thick the bundles stand
side = gradient(mode="linear", freq=(1, 0)) + 0.4 * fbm(freq=3, octaves=4, seed=8690) - 0.2
s    = scatter(count=int(900 + 3800 * dots), density=0.12 + 0.88 * side.clamp(), shape="disc", size=0.0085, scale=(0.55, 1), evenness=0.5, outline="natural", rough=0.35, profile="flat", softness=0.25, seed=6256)
r    = tile_random(s.id, seed=3622).value
u    = (s.uv.x * s.uv.x + s.uv.y * s.uv.y).pow(0.5)
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=2555)
pith = mix("#c99a6a", "#a56a43", (0.7 * side + 0.5 * d.tint - 0.1).clamp()) * (0.6 + 0.8 * d.tone)
dot  = s.height.smoothstep(0.2, 0.5)
eye  = dot * (0.45 - u).smoothstep(0, 0.2)
bund = mix(mix("#4a2015", "#743623", r), "#d2a077", eye * 0.8)
material(relief=0.0008, tile_size=0.2, base=surface(albedo=mix(pith, bund, dot), roughness=0.6 - 0.25 * dot + 0.2 * eye, height=0.5 + 0.2 * dot - 0.25 * eye + 0.12 * d.height))
