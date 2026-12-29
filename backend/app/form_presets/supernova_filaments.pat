# Supernova remnant, 1000 m across: tangled threads of red, green and blue gas from an exploded star, fine as spun glass
flow = vec2(fbm(freq=3, octaves=5, gain=0.55, seed=491) - 0.5, fbm(freq=3, octaves=5, gain=0.55, seed=492) - 0.5)
st1  = scatter(count=1120, size=0.0022, scale=(0.4, 1), softness=1, outline="clean", rough=0, value=(0.1, 0.7), seed=501)
st2  = scatter(count=56, size=0.005, scale=(0.4, 1), softness=1, outline="clean", rough=0, value=(0.6, 1), seed=502)
sta  = max(st1.height, st2.height).pow(2)
stc  = ramp(tile_random(st2.id, seed=503).value, ["#ffd2a0", "#ffffff", "#a8c8ff"])
blast = 0.6        # brightness of the threads
r1   = warp(fbm(freq=4, octaves=5, gain=0.45, mode="ridged", seed=511), by=flow, amount=0.2)
r2   = warp(fbm(freq=5, octaves=5, gain=0.45, mode="ridged", seed=512), by=flow, amount=0.24)
r3   = warp(fbm(freq=7, octaves=4, gain=0.45, mode="ridged", seed=513), by=flow, amount=0.16)
den  = warp(fbm(freq=2, octaves=4, gain=0.5, seed=514), by=flow, amount=0.1).smoothstep(0.3, 0.6)
a    = r1.smoothstep(0.55, 0.97).pow(2) * den
b    = r2.smoothstep(0.58, 0.97).pow(2) * (0.3 + 0.7 * den)
c    = r3.smoothstep(0.6, 0.97).pow(2) * (1.1 - den)
haze = (den * 0.5 + 0.3 * r1)
em   = mix("#000000", "#ff4a2a", a) + mix("#000000", "#4affb0", b * 0.7) + mix("#000000", "#4a90ff", c * 0.9) + mix("#000000", "#3a2050", haze * 0.35)
col  = mix(mix(mix("#202228", "#8a4034", a * 0.8), "#4a8a70", b * 0.7), "#4a6a9a", c * 0.7)
material(relief=0.012, tile_size=1000, base=surface(albedo=col, roughness=0.9, height=0.5 * a + 0.4 * b + 0.3 * c, emissive=em * (0.4 + 1.8 * blast) + stc * sta * 1.5))
