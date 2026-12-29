# Sea glass beach, 25 cm across: frosted green, white, blue and amber glass worn smooth by the waves among small pebbles
glass = 0.6        # share of glass
p    = rocks(size=0.085, smallest=0.018, large=0.6, amount=1, patchy=0.1, chunky=0.45, rough=0.12, rounding=0.75, seed=121)
r, s = tile_random(p.id, seed=122).value, tile_random(p.id, seed=123).value
f    = tile_random(p.face, seed=124).value
d    = fine_detail(id=p.id, size=0.02, specks=0.5, pits=0.4, seed=125)
is_g = (glass - s).threshold(0)
thin = p.height.smoothstep(0.2, 0.85)
gl   = ramp(r, [(0, "#4e9b72"), (0.24, "#c9ddd8"), (0.5, "#8fc4a8"), (0.62, "#a8622a"), (0.74, "#3f78a8"), (0.82, "#d6e4e2"), (0.93, "#7fc0c4")], interpolation="constant")
gl   = mix(gl * 0.75, mix(gl, "#f0eee8", 0.45), 0.5 * thin + 0.3 * f + 0.2 * d.tone)
st   = ramp(r, ["#8d857a", "#b5aa99", "#6f7274", "#a08470"]) * (0.55 + 0.85 * d.tone)
sand = mix("#a8957a", "#cbb999", fbm(freq=110, octaves=4, gain=1.0, seed=126))
col  = mix(mix(st, gl, is_g), sand, p.ground)
material(relief=0.09, tile_size=0.25, base=surface(albedo=col, roughness=mix(mix(0.7, 0.42 + 0.12 * d.tone, is_g), 0.92, p.ground), height=p.height + 0.006 * d.height))
