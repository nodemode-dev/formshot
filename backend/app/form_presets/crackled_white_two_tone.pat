# Two-tone crackle glaze, 18 cm across: thick grey-white glaze with bold black cracks and a second net of fine golden ones between
stain = 0.6        # how strongly the cracks are stained
gloss = 0.5        # how glossy it is
@pixel(units=1, out="big sml sh")
def nets(x, y):
    x2 = x + 0.015 * noise(x, y, 0.2, 0.2, 139) + 0.004 * noise(x, y, 0.05, 0.05, 150)
    y2 = y + 0.015 * noise(x, y, 0.2, 0.2, 157) + 0.004 * noise(x, y, 0.05, 0.05, 166)
    d, w = cells(x2, y2, 0.2, 174)
    e, v = cells(x2, y2, 0.075, 185)
    return d, e, 0.5 * w + 0.5 * v
p    = nets()
fld  = fbm(freq=5, octaves=3, seed=192)
big  = p.big.smoothstep(0.0032, 0.0012) * (0.65 + 0.5 * fld)
sml  = p.sml.smoothstep(0.0018, 0.0006)
halo = p.big.smoothstep(0.014, 0.0)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=201)
bub  = scatter(count=700, size=0.002, scale=(0.3, 1), softness=1, seed=209)
material(relief=0.004, tile_size=0.18, base=surface(albedo=mix(mix(mix("#cfccc0", "#e9e6da", 0.5 * soft + 0.5 * p.sh), "#a57a3a", sml * stain), "#2b2725", max(big * (0.4 + stain), 0.18 * halo).clamp()),
    roughness=((0.12 + 0.08 * soft + 0.2 * big) * (1.5 - gloss)).clamp(0.02, 1), height=0.6 + 0.25 * soft + 0.08 * p.sh - 0.25 * big - 0.1 * sml - 0.03 * bub.height))
