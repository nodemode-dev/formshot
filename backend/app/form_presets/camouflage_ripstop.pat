# Woodland camouflage, 60 cm across: four printed colours with torn edges on ripstop cotton, sun-faded, creased
fade = 0.35        # sun fading
def blot(freq, seed, cut):
    return (warp(fbm(freq=freq, octaves=5, gain=0.45, seed=seed), amount=0.05, freq=5, octaves=3, seed=seed + 1) - cut).smoothstep(0, 0.006)
a, b, c = blot(3, 1, 0.5), blot(4, 11, 0.56), blot(5, 21, 0.62)
w    = weave(count=600, rows=600, pattern="twill", over=2, width=1.0, rough=0.4, fibres=6, hairs=0.1, seed=3)
gx, gy = waves(shape="sine", freq=(60, 0)).smoothstep(0.93, 0.99), waves(shape="sine", freq=(0, 60)).smoothstep(0.93, 0.99)
f    = folded(count=(4, 4), fold=0.2, rumple=0.45, crumple=0.4, stiff=0.4, uneven=0.7, seed=4)
soft = fbm(freq=4, octaves=7, gain=0.64, seed=5)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=6)
ink  = mix(mix(mix("#a39a72", "#5f6b3e", a), "#5a4230", b), "#26261f", c)
col  = mix(ink, "#b0aa90", (fade * (0.35 + soft)).clamp() * 0.6 + 0.12 * f.crease) * (0.72 + 0.3 * w.tone + 0.28 * fine)
material(relief=0.024, tile_size=0.6, base=surface(albedo=col, roughness=0.86, height=0.8 * f.height + 0.012 * max(gx, gy) + 0.01 * fine))
