# Glowing crust, 2 m across: great black slabs torn by a few wide violet rifts
heat  = 0.6        # brightness of the glow
k    = fractures(mode="network", scale=3, width=0.045, width_var=0.7, wiggle=0.5, branches=0.7, rough=0.5, seed=39)
r    = tile_random(k.id, seed=40).value
rock = fbm(freq=9, octaves=9, gain=0.62, mode="ridged", seed=41)
d    = fine_detail(size=0.02, specks=0.3, pits=0.5, seed=42)
hot  = k.depth.smoothstep(0.1, 0.7)
halo = (0.06 - k.dist).smoothstep(0, 0.06) * 0.25
col  = mix("#26232c", "#3d3845", (0.5 * rock + 0.3 * r + 0.2 * d.tone).clamp())
material(relief=0.03, tile_size=2, base=surface(albedo=col, roughness=0.85 - 0.3 * hot, height=0.5 + 0.35 * rock + 0.15 * r - 0.6 * k.depth, emissive="#b25aff" * ((hot + halo * rock) * heat * 1.6)))
