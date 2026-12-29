# Studio floor, 1.5 m across: years of drips and flung paint on grey boards, dots inside dots, a few skid marks
messy = 0.6        # how much paint
b    = planks(count=(2, 10), length_var=0.6, gap=0.003, bevel=0.003, wear=0.4, seed=1)
w    = wood_grain(uv=b.uv, id=b.id, ring_scale=8, fiber_scale=200, knots=0.15, checks=0.15, seed=2)
def flick(n, size, seed):
    return scatter(count=n, size=size, scale=(0.12, 1), profile="dome", softness=0.35, rough=0.6, seed=seed)
a, c, e = flick(int(90 * messy), 0.055, 3), flick(int(420 * messy), 0.018, 4), flick(int(2400 * messy), 0.005, 5)
line = scratches(count=int(26 * messy), length=(0.1, 0.45), width=0.006, angle_spread=180, curve=1.0, breakup=0.25, profile="round", seed=6)
hue  = [(0, "#e9e4d6"), (0.2, "#c8372f"), (0.34, "#2f62a8"), (0.48, "#e6b530"), (0.62, "#2f8a5c"), (0.74, "#26262a"), (0.86, "#e58aa0")]
ka, kc, ke = ramp(tile_random(a.id, seed=7).value, hue, interpolation="constant"), ramp(tile_random(c.id, seed=8).value, hue, interpolation="constant"), ramp(tile_random(e.id, seed=9).value, hue, interpolation="constant")
ma, mc, me = a.height.smoothstep(0.03, 0.06), c.height.smoothstep(0.05, 0.1), e.height.smoothstep(0.1, 0.3)
ml   = line.smoothstep(0.2, 0.35)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=10)
wood = ramp(w.grain, [(0, "#6f675c"), (0.5, "#8f867a"), (1, "#aca395")]) * (0.85 + 0.3 * soft)
wood = mix(wood, "#2a251f", b.gap)
col  = mix(mix(mix(mix(wood, ke, me), "#e9e4d6", ml), kc, mc), ka, ma)
on   = max(max(ma, mc), max(me, ml))
material(relief=0.0035, tile_size=1.5, base=surface(albedo=col, roughness=mix(0.8, 0.38, on), height=0.6 * b.height + 0.12 * w.height + 0.22 * max(max(a.height, 0.7 * c.height), max(0.4 * e.height, 0.5 * ml))))
