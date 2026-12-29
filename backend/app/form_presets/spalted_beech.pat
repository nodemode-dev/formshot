# Spalted beech, 40 cm across: black zone lines wandering like a map drawn in ink, bleached and brown areas between
ink   = 0.75  # how black the zone lines are
rot   = 0.7  # grey-brown colour of the decay
fib  = aniso_noise(scale=(200, 6), octaves=4, gain=0.7, seed=2225)

@pixel(units=1, out="field area")
def zones(x, y):
    a = fbm(x, y, 0.3, 0.5, 61, 6, 0.42) + 0.06 * fbm(x, y, 0.04, 0.07, 62, 5, 0.6)
    return a, 0.5 + 0.5 * fbm(x, y, 0.4, 0.6, 63, 5, 0.55)
z    = zones()
def edge(level, wide):
    return 1 - ((z.field - level) / wide).abs().clamp()
d    = fine_detail(size=0.015, specks=0.25, pits=0.2, seed=2647)
thin = max(max(edge(0.08, 0.03), edge(-0.22, 0.024)), 0.8 * edge(0.36, 0.02))
haze = max(edge(0.10, 0.09), edge(-0.2, 0.07))
wood = ramp(0.6 * fib + 0.4 * z.area, [(0.2, "#c59a6c"), (0.5, "#dab98c"), (0.85, "#ead2aa")])
bad  = ramp(0.6 * fib + 0.4 * z.area, [(0.2, "#7d5f42"), (0.85, "#ad8d68")])
inside = (z.field - 0.08).smoothstep(-0.005, 0.005) * (0.36 - z.field).smoothstep(-0.005, 0.005) + (-0.22 - z.field).smoothstep(-0.005, 0.005)
wood = mix(wood, bad, inside * rot) * (0.8 + 0.4 * d.tone)
wood = mix(mix(wood, "#6b4a30", haze * 0.35 * d.tint), "#26201b", (thin * 1.6).clamp() * ink)
material(relief=0.0006, tile_size=0.4, base=surface(albedo=wood, roughness=0.36 + 0.14 * inside * rot + 0.06 * fib, height=0.5 + 0.1 * fib - 0.12 * inside * rot * d.pits - 0.08 * thin))
