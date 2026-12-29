# Toon dirt, 1.5 m across: warm brown earth with soft painted patches, half-buried pebbles and small tufts
stones = 0.5       # number of pebbles
soft = warp(fbm(freq=4, octaves=3, gain=0.42, seed=1), amount=0.06, freq=5, seed=2)
fleck = warp(fbm(freq=14, octaves=2, gain=0.4, seed=3), amount=0.02, freq=10, seed=4)
p    = scatter(count=int(120 * stones), shape="pebble", size=0.035, scale=(0.25, 1), evenness=0.6, softness=1, value=(0.6, 1), rough=0.15, seed=5)
r    = tile_random(p.id, seed=6).value
tf   = scatter(count=16, shape="tuft", size=0.05, scale=(0.6, 1), angle=-90, angle_spread=30, evenness=0.7, seed=7)
base_ = mix(mix("#8f5f3e", "#a8734c", soft.smoothstep(0.42, 0.47)), "#bd8a5c", soft.smoothstep(0.56, 0.6))
base_ = mix(base_, "#7a4e34", fleck.smoothstep(0.66, 0.69) * 0.7)
on   = p.height.smoothstep(0.08, 0.16)
st   = mix("#8f8a92", "#b9b2b0", r)
st   = mix(st * 0.8, st * 1.15, p.height.smoothstep(0.4, 0.55))
gr   = tf.height.smoothstep(0.05, 0.12)
material(relief=0.03, tile_size=1.5, base=surface(albedo=mix(mix(base_, st, on), "#7fb04a", gr), roughness=0.88, height=0.35 * soft + 0.08 * fleck + 0.45 * p.height + 0.3 * gr * (0.4 + 0.6 * tf.height)))
