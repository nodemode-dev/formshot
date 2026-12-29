# Cheesecloth, 10 cm across: loose crimped cotton gauze, open holes, threads that wander and bunch
loose = 0.5        # how far the threads have wandered
w0   = weave(count=52, rows=50, width=0.4, across_width=0.42, rough=0.9, fibres=9, twist=0.5, hairs=0.6, seed=1)
flow = vec2(fbm(freq=9, octaves=4, gain=0.55, seed=2) - 0.5, fbm(freq=9, octaves=4, gain=0.55, seed=3) - 0.5)
h    = warp(w0.height, by=flow, amount=0.05 * loose)
tone = warp(w0.tone, by=flow, amount=0.05 * loose)
hair = warp(w0.hairs, by=flow, amount=0.05 * loose)
soft = fbm(freq=4, octaves=5, gain=0.6, seed=4)
on   = max(h.smoothstep(0.05, 0.2), hair.smoothstep(0.2, 0.7) * 0.7)
cloth = mix("#b9b09c", "#f3eddf", tone) * (0.8 + 0.2 * soft)
material(relief=0.016, tile_size=0.1, base=surface(albedo=mix("#5b5548", cloth, on), roughness=0.9, height=0.75 * h + 0.2 * soft + 0.05 * hair, opacity=on))
