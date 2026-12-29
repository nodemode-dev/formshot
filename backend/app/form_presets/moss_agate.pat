# Moss agate, 25 cm across: dendrites of dark green fern frozen in milky, faintly banded chalcedony
fern = 0.5         # how much green has grown in
milk = warp(fbm(freq=3, octaves=6, gain=0.55, seed=1), amount=0.06, freq=3, seed=2)
band = 0.5 + 0.5 * sin(milk * 6.2832 * 9)
frond = warp(fbm(freq=9, octaves=8, gain=0.8, mode="ridged", seed=3), amount=0.03, freq=14, octaves=4, seed=5)
bed  = fbm(freq=4, octaves=6, gain=0.6, seed=6)
grow = (frond + 0.9 * bed - 1.28 + 0.36 * fern).smoothstep(0.0, 0.09)
d    = fine_detail(size=0.008, specks=0.3, pits=0.03, seed=4)
clear = ramp(0.7 * milk + 0.3 * band, [(0.2, "#a9b3ac"), (0.5, "#c9cfc5"), (0.8, "#e4e2d6")])
green = mix("#5d7f4e", "#1b3a26", (grow * (0.5 + d.tone)).clamp())
material(relief=0.0003, tile_size=0.25, base=surface(albedo=mix(clear, green, grow * 0.92) * (0.85 + 0.3 * d.tone), roughness=0.07 + 0.06 * milk, height=0.5 + 0.08 * d.height + 0.03 * band))
