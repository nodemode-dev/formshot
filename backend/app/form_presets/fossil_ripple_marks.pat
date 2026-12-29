# Rippled sandstone, 1 m across: a sea floor turned to stone: sharp-crested ripples that fork and join, worm trails across them

trails = 0.5       # worm trails
@pixel(units=14, out="wave crest")
def sea(x, y):
    t = y + 0.55 * noise(x, y, 5, 5, 761) + 0.3 * noise(x, y, 2.4, 2, 762) + 0.08 * fbm(x, y, 0.8, 0.8, 763, 3)
    f = t - floor(t)
    up = f / 0.62 if f < 0.62 else (1 - f) / 0.38
    return up ** 1.35, f
s = sea()
worm = scatter(count=60, shape="line", size=0.09, scale=(0.3, 1), aspect=0.09, rough=1, value=(0.5, 1), seed=765)
sand = fbm(freq=120, octaves=4, gain=0.9, seed=766)
d = fine_detail(size=0.02, specks=0.6, pits=0.4, seed=767)
flake = broken_plates(size=0.12, stretch=1.5, amount=0.18, tilt=0, stray=1, seed=768)
hue = palette(colors=[(0, "#a98d73"), (0.4, "#b99c7f"), (0.7, "#94775f"), (0.9, "#a4705a")], size=0.3, seed=769)
stone = hue * (0.62 + 0.3 * s.wave) * (0.5 + 0.6 * d.tone + 0.4 * sand)
stone = mix(stone, "#c7ab8b", 0.5 * worm * trails)
material(relief=0.03, tile_size=1, base=surface(albedo=stone, roughness=0.88 + 0.08 * d.tone, height=0.25 + 0.5 * s.wave + 0.3 * trails * worm + 0.05 * sand + 0.07 * d.height + 0.1 * flake.height))
