# Oiled cold-rolled steel, 50 cm across: satin steel sheet fresh from the coil, preserving oil pulled into films, drops and a wiped hand print
oil = 0.5          # how much oil is left
hair = aniso_noise(scale=(260, 5), octaves=3, gain=0.8, seed=216)
pool = warp(fbm(freq=3, octaves=4, gain=0.45, seed=223), amount=0.09, freq=3, octaves=3, seed=230)
wipe = scratches(count=26, bundle_size=22, bundle_width=0.06, length=(0.15, 0.4), width=0.004, angle=-35, angle_spread=40, curve=0.6, profile="round", seed=237)
wet  = (pool - 0.62 + 0.3 * oil - 0.1 * wipe).smoothstep(0, 0.05)
thick = (pool - 0.62 + 0.3 * oil).clamp() * 5
film = ramp((thick * 1.7 + 0.2 * hair).fract(), [(0, "#c9b98e"), (0.25, "#c4a6b4"), (0.5, "#a4b5cc"), (0.75, "#b4c8b2"), (1, "#c9b98e")])
drop = colonies(size=0.014, levels=2, amount=0.18, lobes=0.1, edge=0, rough=0.1, texture="smooth", rim_width=0.005, seed=244)
on   = max(wet, drop.mask)
steel = mix("#a4a8ab", "#cdd0d2", 0.7 * hair + 0.3 * pool)
material(relief=0.003, tile_size=0.5, base=surface(albedo=mix(steel, film, wet * (0.75 - 0.5 * thick.clamp())), metallic=1, roughness=mix(0.3 + 0.14 * hair, 0.07, on), height=0.5 + 0.06 * hair + 0.12 * wet * thick.clamp() + 0.35 * drop.height))
