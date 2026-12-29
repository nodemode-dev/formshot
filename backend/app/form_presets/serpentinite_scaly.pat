# Scaly serpentinite, 50 cm across: slippery dark green lens-shaped scales with polished, scratched skins and pale fibrous seams

polish = 0.6       # how polished the slipped skins are
bend = vec2(fbm(freq=2, octaves=4, seed=191) - 0.5, fbm(freq=2, octaves=4, seed=192) - 0.5)
a = worley(scale=12, stretch=3, along="x", bend=0.35, seed=193)
lens = warp(a.border, by=bend, amount=0.18)
who = warp(tile_random(a.id, seed=194).value, by=bend, amount=0.18)
tip = warp(a.f1, by=bend, amount=0.18)
slick = warp(aniso_noise(scale=(3, 190), octaves=3, gain=0.6, seed=195), by=bend, amount=0.18)
d = fine_detail(size=0.02, specks=0.3, pits=0.05, cracks=0.2, seed=196)
seam = (0.06 - lens).smoothstep(0, 0.06)
cloud = fbm(freq=9, octaves=6, gain=0.62, seed=197)
green = ramp(0.55 * who + 0.5 * cloud, [(0.2, "#22312a"), (0.45, "#36513f"), (0.65, "#54755a"), (0.85, "#8aa67f")]) * (0.55 + 0.4 * slick + 0.5 * d.tone)
stone = mix(green, "#a9bfa2", seam * 0.55 * cloud.smoothstep(0.4, 0.6))
material(relief=0.02, tile_size=0.5, base=surface(albedo=stone, roughness=0.5 - 0.36 * polish * (1 - seam) + 0.2 * slick * d.tone + 0.05, height=0.3 + 0.5 * lens.pow(0.5) + 0.2 * tip * who + 0.04 * slick + 0.05 * d.height - 0.1 * seam))
