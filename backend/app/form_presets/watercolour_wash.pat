# Watercolour wash, 30 cm across: blooms and hard drying edges of blue and rose on toothy cotton paper
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=1) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=2) - 0.5)
wetn = 0.6         # how freely it ran
a    = warp(fbm(freq=2, octaves=5, gain=0.5, seed=3), by=flow, amount=0.22)
b    = warp(fbm(freq=3, octaves=5, gain=0.5, seed=4), by=flow, amount=0.2)
c    = warp(fbm(freq=3, octaves=6, gain=0.55, seed=5), by=flow, amount=0.26)
def pool(f, lvl):
    return (f - lvl).smoothstep(0, 0.012) * 0.45 + (0.05 - abs(f - lvl - 0.012)).smoothstep(0.02, 0.05) * 0.4 + (f - lvl).smoothstep(0, 0.35) * 0.35
tooth = fbm(freq=70, octaves=4, gain=0.7, seed=6)
gran = tooth.smoothstep(0.6, 0.35)
paper = mix("#e6e0d2", "#f6f2e8", tooth)
pa, pb, pc = pool(a, 0.46) * (0.6 + 0.6 * wetn), pool(b, 0.52) * (0.6 + 0.6 * wetn), pool(c, 0.58) * (0.6 + 0.6 * wetn)
wash = paper * mix("#ffffff", "#4f86b8", (pa * (0.75 + 0.5 * gran)).clamp())
wash = wash * mix("#ffffff", "#c9667e", (pb * (0.75 + 0.5 * gran)).clamp())
wash = wash * mix("#ffffff", "#6a5a9e", (pc * (0.75 + 0.5 * gran)).clamp())
material(relief=0.0045, tile_size=0.3, base=surface(albedo=wash, roughness=0.88, height=0.7 * tooth + 0.2 * fbm(freq=8, octaves=4, seed=7)))
