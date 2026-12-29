# Watered crucible steel, 8 cm across: the fine grey net of old wootz blades, pale carbide threads drifting like silk in dark water
etch_ = 0.5        # depth of the acid etch
layers_ = 7       # layers in the billet (4 to 14)
flow = vec2(fbm(freq=3, octaves=4, gain=0.55, seed=109) - 0.5, fbm(freq=3, octaves=4, gain=0.55, seed=116) - 0.5)
silk = warp(aniso_noise(scale=(9, 44), octaves=4, gain=0.6, seed=123), by=flow, amount=0.14)
f    = 0.35 * silk
band = (0.5 + 0.5 * sin(f * 6.2832 * layers_)).smoothstep(0.3, 0.7)
broad = 0.5 + 0.5 * sin(f * 6.2832 * 3 + 1.3)
tone = (band * (0.7 + 0.3 * broad)).clamp()
fine = fbm(freq=110, octaves=4, gain=0.85, seed=130)
scr  = scratches(count=300, length=(0.02, 0.12), width=0.0006, angle_spread=180, curve=0.2, seed=137)
material(relief=0.0012, tile_size=0.08, base=surface(albedo=mix("#84888c", "#d6d8d6", tone) * (0.92 + 0.13 * fine), metallic=1, roughness=mix(0.48, 0.17, tone) + 0.05 * fine + 0.05 * scr, height=0.4 + 0.5 * etch_ * tone + 0.05 * fine - 0.05 * scr))
