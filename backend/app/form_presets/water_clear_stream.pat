# Clear stream over stones, 90 cm across: shallow brook with rounded stones showing through, sunlit ripples and bent light lines on top
f = vec2(fbm(freq=4, octaves=3, gain=0.5, seed=191) - 0.5, fbm(freq=4, octaves=3, gain=0.5, seed=192) - 0.5)
speed = 0.5        # how strongly the surface ripples
p    = rocks(size=0.12, smallest=0.016, large=0.7, amount=1, patchy=0.1, chunky=0.5, rough=0.1, rounding=0.95, seed=193)
bx   = warp(aniso_noise(scale=(8, 4), octaves=3, gain=0.5, seed=194), by=f, amount=0.1)
r, s = tile_random(p.id, seed=195).value, tile_random(p.id, seed=196).value
d    = fine_detail(id=p.id, size=0.03, specks=0.5, pits=0.2, seed=197)
st   = ramp(r, ["#a3703f", "#565d55", "#c2a878", "#84553a", "#d2c5a6", "#454e4e"]) * (0.3 + 0.7 * p.height + 0.4 * d.tone)
st   = mix(st, "#7f7440", (s - 0.6).smoothstep(0, 0.1) * d.tint * 0.6)
sand = mix("#7d6c4c", "#a08c66", fbm(freq=90, octaves=4, gain=0.9, seed=198))
low  = mix(warp(st, by=f, amount=0.03), sand, p.ground)
a    = warp(worley(scale=9, stretch=1, jitter=0.9, seed=199).edge, by=f, amount=0.12)
net  = (1 - a).clamp().pow(7)
col  = mix(mix(low, "#4a6a58", 0.08 + 0.3 * (1 - p.height)), "#e8e4bf", net.pow(1.6) * 0.3)
rip  = warp(fbm(freq=9, octaves=3, gain=0.45, mode="ridged", seed=200), by=f, amount=0.08)
material(relief=0.018, tile_size=0.9, base=surface(albedo=col, roughness=0.04, height=(0.3 + speed) * (0.6 * bx + 0.35 * rip) + 0.25 * p.height))
