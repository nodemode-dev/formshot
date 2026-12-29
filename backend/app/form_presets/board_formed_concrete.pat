# Board-formed concrete, 2 m across: the print of rough sawn planks, fins of mortar at every joint, pour shade by pour
grain_ = 0.6       # how clearly the wood printed
b    = planks(count=(2, 12), length_var=0.6, gap=0.002, bevel=0.002, height_var=0.55, wear=0.4, seed=1)
w    = wood_grain(uv=b.uv, id=b.id, ring_scale=9, ring_warp=0.4, fiber_scale=180, fiber_strength=0.7, knots=0.3, checks=0.1, seed=2)
r, s = tile_random(b.id, seed=3).value, tile_random(b.id, seed=4).value
c    = cast_concrete(holes=0.35, tie_size=0.01, ties=[(0.25, 0.5), (0.75, 0.5)], repeat=(1, 1), joints=0, crumbled=0.2, seed=5)
fin  = b.gap * fbm(freq=16, octaves=6, gain=0.7, seed=6).smoothstep(0.4, 0.6)
grey = mix("#85827d", "#b2afa9", 0.35 * r + 0.3 * (1 - w.grain) + 0.35 * c.tone) * (0.62 + 0.76 * c.tone)
material(relief=0.008, tile_size=2.0, base=surface(albedo=mix(mix(grey, "#4a4743", c.holes * 0.8), "#c6c3bc", fin * 0.4), roughness=0.84 + 0.08 * s,
    height=0.35 * r + 0.18 * grain_ * (1 - w.grain) + 0.35 * fin + 0.25 * c.height))
