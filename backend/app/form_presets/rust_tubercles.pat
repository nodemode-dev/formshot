# Rust tubercles, 20 cm across: the inside of an old water main, brown knobs grown over each other, split tops showing black and ochre
split = 0.4        # burst knobs
b    = scatter(count=190, size=0.075, scale=(0.25, 1), value=(0.35, 1), profile="dome", softness=1, rough=0.6, outline="natural", evenness=0.4, seed=169)
r    = tile_random(b.id, seed=176).value
lump = fbm(freq=26, octaves=6, gain=0.68, seed=183)
h    = warp(b.height, amount=0.008, freq=14, octaves=4, seed=190)
rad  = (b.uv.x * b.uv.x + b.uv.y * b.uv.y).pow(0.5)
crack = (0.16 + 0.25 * (lump - 0.5) - abs(rad - 0.35 - 0.3 * (lump - 0.5))).smoothstep(0, 0.12) * (split * 1.3 - r).smoothstep(0, 0.05) * h.smoothstep(0.1, 0.3)
d    = fine_detail(size=0.02, specks=0.5, pits=0.5, bumps=0.5, seed=197)
pal  = palette(id=b.id, colors=["#8a4a28", "#b06a34", "#6b3822", "#c78a48", "#97592f"], size=0.05, pieces=0.5, seed=204) * (0.5 + d.tone)
low  = (0.3 - h).smoothstep(0, 0.3)
material(relief=0.11, tile_size=0.2, base=surface(albedo=mix(mix(pal, "#3a2a24", low * 0.75), "#2c2523", crack * 0.9), metallic=0, roughness=0.86 + 0.1 * d.tone - 0.3 * crack, height=h + 0.14 * lump + 0.07 * d.height - 0.16 * crack))
