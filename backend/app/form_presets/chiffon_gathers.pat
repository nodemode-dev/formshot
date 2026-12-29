# Chiffon, 50 cm across: very soft fine gathers falling from top to bottom, rose fading to apricot, matt and see-through at the edges
flow_ = 0.5        # how far the gathers wander
by_  = vec2(fbm(freq=2, octaves=2, gain=0.5, seed=787) - 0.5, fbm(freq=2, octaves=1, seed=769) - 0.5)
a    = warp(aniso_noise(scale=(16, 1), octaves=4, gain=0.55, seed=547), by=by_, amount=0.32 * flow_)
b    = warp(aniso_noise(scale=(30, 2), octaves=3, gain=0.6, seed=410), by=by_, amount=0.32 * flow_)
gath = (0.65 * a + 0.35 * b)
crep = fbm(freq=128, octaves=3, gain=1.0, seed=64)
tint = warp(waves(shape="sine", freq=(0, 1)), amount=0.1, freq=2, octaves=2, seed=462)
col  = mix(mix("#c9767f", "#f0bdbb", gath.smoothstep(0.3, 0.7)), mix("#d89a68", "#f5d3ad", gath.smoothstep(0.3, 0.7)), tint)
material(relief=0.05, tile_size=0.5, base=surface(albedo=col * (0.88 + 0.22 * crep), roughness=0.72 + 0.12 * crep, height=gath + 0.02 * crep))
