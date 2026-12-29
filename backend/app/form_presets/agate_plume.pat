# Plume agate, 10 cm across: feathery red and gold plumes rising like smoke through clear grey chalcedony

plumes = 0.6       # how much plume has grown
up = vec2(fbm(freq=3, octaves=6, gain=0.6, seed=2051) - 0.5, 0.5 * (fbm(freq=3, octaves=6, gain=0.6, seed=2052) - 0.5))
col = warp(aniso_noise(scale=(6, 2), octaves=2, gain=0.5, seed=2053), by=up, amount=0.3)
curl = warp(fbm(freq=7, octaves=9, gain=0.66, mode="billow", seed=2054), by=up, amount=0.12)
fluff = fbm(freq=22, octaves=7, gain=0.72, mode="billow", seed=2055)
g = col + 0.55 * (0.5 - curl) + 0.3 * (0.5 - fluff)
on = (g - 0.9 + 0.62 * plumes).smoothstep(0, 0.05)
deep = (g - 0.9 + 0.62 * plumes).smoothstep(0, 0.3)
d = fine_detail(size=0.015, specks=0.2, pits=0.03, seed=2056)
clear = mix("#a7a9aa", "#d5d4cd", fbm(freq=3, octaves=5, seed=2057))
line = 0.5 + 0.5 * sin(6.2832 * 14 * warp(gradient(freq=(0, 1)), amount=0.05, freq=3, seed=2058))
clear = clear * (0.94 + 0.08 * line)
plume = ramp(deep + 0.35 * (fluff - 0.35), [(0.05, "#f0dba0"), (0.25, "#e0a23f"), (0.5, "#c2522a"), (0.8, "#7c2420"), (1, "#4a1a1c")])
stone = mix(clear, plume, on) * (0.72 + 0.56 * d.tone)
material(relief=0.0004, tile_size=0.1, base=surface(albedo=stone, roughness=0.07 + 0.06 * d.tone, height=0.5 + 0.06 * d.height))
