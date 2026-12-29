# Deep green moss, 40 cm across: dense soft cushions
full  = 0.6        # height of the cushions
w    = worley(scale=8, bend=0.7, seed=1)
s    = worley(scale=100, bend=0.4, seed=2)
dome = (1 - w.f1.pow(1.6)).clamp() * w.border.smoothstep(0, 0.35)
tuft = (1 - s.f1).clamp()
fuzz = fbm(freq=110, octaves=5, gain=0.92, seed=3)
tone = (0.4 * tuft + 0.3 * fuzz + 0.3 * dome).clamp()
col  = ramp(tone, [(0.0, "#263a16"), (0.33, "#375022"), (0.67, "#48682e"), (1.0, "#5f8040")])
material(relief=0.035, tile_size=0.4, base=surface(albedo=col, roughness=0.93, height=0.9 * full * dome + 0.14 * tuft + 0.08 * fuzz))
