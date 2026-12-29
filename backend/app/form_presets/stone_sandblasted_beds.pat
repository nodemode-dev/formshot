# Sandblasted slab, 60 cm across: layered stone blasted until the soft beds sank and the hard ones stand out as smooth fine ridges

blast = 0.6        # how far the soft beds went
bend = vec2(0.3 * (fbm(freq=2, octaves=3, seed=1381) - 0.5), fbm(freq=2, octaves=4, gain=0.45, seed=1382) - 0.5)
a = warp(aniso_noise(scale=(2, 26), octaves=2, gain=0.6, seed=1383), by=bend, amount=0.14)
b = warp(aniso_noise(scale=(3, 90), octaves=2, gain=0.6, seed=1384), by=bend, amount=0.14)
hard = (a + 0.35 * (b - 0.5)).smoothstep(0.44, 0.56)
grit = fbm(freq=100, octaves=4, gain=0.85, seed=1385)
d = fine_detail(size=0.02, specks=0.5, pits=0.1, seed=1386)
rock_ = palette(colors=[(0, "#b98d80"), (0.45, "#c99f91"), (0.75, "#a5796d"), (0.93, "#d4b2a2")], size=0.2, seed=1387) * (0.58 + 0.84 * d.tone)
stone = mix(rock_ * (0.7 + 0.5 * grit), mix("#e5cfc2", "#d4b0a0", b) * (0.75 + 0.5 * d.tone), hard)
material(relief=0.02, tile_size=0.6, base=surface(albedo=stone, roughness=mix(0.92, 0.5, hard) + 0.06 * d.tone, height=0.2 + blast * 0.65 * hard + 0.1 * b * hard + 0.12 * grit * (1 - hard) + 0.05 * d.height))
