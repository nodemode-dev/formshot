# Black slate, 1.5 m across: in chevrons, blue-black layers split by hand, polished
veins = 0.6        # strength of the veins
gloss = 0.9       # polish of the surface
@pixel(units=8, out="height id uv")
def lay(x, y):
    c = floor(x)
    u = x - c
    s = u
    if c % 2 > 0.5:
        s = 1 - u
    v = (y + s * 0.75) * 2
    j = floor(v)
    f = v - j
    e = min(min(u, 1 - u), min(f, 1 - f) * 0.4)
    return smoothstep(e, 0.0048, 0.0048 + 0.0096), 1 + c + 8 * ((j + 4 * 8) % (2 * 8)), (s, f)
t    = lay()
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
line = warp(aniso_noise(scale=(5, 14), octaves=6, gain=0.6, seed=23), amount=0.07, freq=4, octaves=4, seed=24).smoothstep(0.55, 0.8) * 0.7
split = warp(fbm(freq=5, octaves=7, gain=0.56, mode="ridged", seed=26), amount=0.05, freq=5, octaves=3, seed=27)
stone = palette(id=t.id, colors=[(0.0, "#2c2f33"), (0.33, "#383b40"), (0.67, "#45484d"), (1.0, "#26282c")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#6a6c70", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#8f8a82", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.0022, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height + 0.55 * split) * face * 0.35))
