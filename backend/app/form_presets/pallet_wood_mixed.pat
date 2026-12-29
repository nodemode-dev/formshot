# Reclaimed pallet boards, 1.5 m across: mixed species and leftover paint, saw marks, nail holes ringed with rust
colours = 0.4      # share of boards that kept old paint
b    = planks(count=(2, 9), length_var=0.6, gap=0.007, bevel=0.004, height_var=0.45, wear=0.8, width_var=0.4, seed=1)
w    = wood_grain(uv=b.uv, id=b.id, ring_scale=8, ring_warp=0.4, fiber_scale=200, fiber_strength=0.7, knots=0.35, checks=0.35, seed=2)
r, s, q = tile_random(b.id, seed=3).value, tile_random(b.id, seed=4).value, tile_random(b.id, seed=5).value
kind = ramp(r, [(0, "#b18a5a"), (0.25, "#7d6a55"), (0.45, "#9a6238"), (0.65, "#8c8378"), (0.85, "#6a432a")], interpolation="constant")
wood = kind * (0.55 + 0.75 * w.grain) * (0.8 + 0.35 * q)
wood = mix(mix(wood, "#33231a", w.knots * 0.7), "#1d1612", w.checks * 0.8)
old  = peel_off(height=b.height + 0.4 * w.height, id=b.id, amount=0.55, size=0.03, stretch=4, direction="x", rough=0.8, seed=6)
coat = ramp(q, [(0, "#5f8790"), (0.35, "#b5b19f"), (0.6, "#8a3a2c"), (0.8, "#58704f")], interpolation="constant")
has  = (colours - s).smoothstep(0, 0.01) * (1 - old.gone) * (1 - b.gap)
saw  = waves(shape="triangle", freq=(64, 3)) * (tile_random(b.id, seed=7).value - 0.5).smoothstep(0, 0.1)
nail = scatter(count=60, size=0.004, scale=(0.8, 1), profile="flat", seed=8) * (1 - b.gap)
halo = nail.blur(0.004).auto_levels() * 0.7
fin  = mix(mix(wood, coat * (0.75 + 0.4 * w.grain), has * 0.9), "#6b3a20", halo * 0.7)
material(relief=0.011, tile_size=1.5, base=surface(albedo=mix(mix(fin, "#241d19", nail * 0.85), "#14100d", b.gap), roughness=0.84 - 0.15 * has,
    height=0.75 * b.height + (0.16 * w.height + 0.03 * saw + 0.04 * has - 0.1 * nail) * (1 - b.gap)))
