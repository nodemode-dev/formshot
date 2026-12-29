# Ball-nose finished mould, 16 cm across: a sculpted tool steel form with the scallop ridges of the ball cutter running over hill and hollow
ridge = 0.5        # height of the scallops
hill = fbm(freq=2, octaves=1, seed=566)
step_ = tiles(count=(1, 30), gap=0, bevel=0, align="edge")
v    = abs(step_.uv.y - 0.5) * 2
r    = tile_random(step_.id, seed=573).value
fine = aniso_noise(scale=(200, 30), octaves=3, gain=0.8, seed=580)
oil  = fbm(freq=6, octaves=8, gain=0.68, seed=587).smoothstep(0.48, 0.7)
burn = 0.3         # coolant stains
material(relief=0.07, tile_size=0.16, base=surface(albedo=mix(mix("#8f9396", "#d0d3d4", 0.6 * v.pow(3) + 0.2 * r + 0.2 * fine), "#a3917a", oil * burn), metallic=1, roughness=0.2 + 0.12 * fine + 0.1 * r + 0.2 * oil * burn, height=1.4 * hill + 0.09 * ridge * v.pow(2.4) + 0.004 * r))
