# Golden moss, 40 cm across: star-shaped tufts in loose cushions
full  = 0.6        # height of the cushions
w    = worley(scale=13, bend=0.9, seed=23)
s    = worley(scale=46, bend=0.4, seed=24)
dome = (1 - w.f1.pow(1.6)).clamp() * w.border.smoothstep(0, 0.35)
tuft = (1 - s.f1).clamp()
fuzz = fbm(freq=110, octaves=5, gain=0.92, seed=25)
tone = (0.4 * tuft + 0.3 * fuzz + 0.3 * dome).clamp()
col  = ramp(tone, [(0.0, "#5f5f1f"), (0.33, "#7d7a2c"), (0.67, "#9c963c"), (1.0, "#bdb555")])
material(relief=0.035, tile_size=0.4, base=surface(albedo=col, roughness=0.93, height=0.9 * full * dome + 0.14 * tuft + 0.08 * fuzz))
