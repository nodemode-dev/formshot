# Painted tongue-and-groove panelling, 1.2 m across: sage eggshell on narrow boards, a bead beside every joint, brush marks
brushy = 0.5       # how strong the brush marks are
@pixel(units=12, out="height id gap")
def boards(x, y):
    i = floor(x)
    a = x - i
    e = min(a, 1 - a)
    bead = 0
    q = abs(a - 0.1)
    if q < 0.055:
        bead = sqrt(1 - (q / 0.055) ** 2)
    groove = max(smoothstep(e, 0.025, 0.0), smoothstep(abs(a - 0.17), 0.02, 0.0) * 0.6)
    return 0.8 + 0.2 * bead * smoothstep(q, 0.055, 0.045) - 0.8 * groove, 1 + i, groove
b    = boards()
r    = tile_random(b.id, seed=2).value
hair = aniso_noise(scale=(300, 6), octaves=4, gain=0.75, seed=3)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=4)
d    = fine_detail(id=b.id, size=0.03, specks=0.25, pits=0.1, seed=5)
paint = mix("#8a987f", "#a5b199", 0.4 * hair + 0.3 * soft + 0.3 * r) * (0.8 + 0.4 * d.tone)
rub  = (b.height.smoothstep(0.85, 0.98) * soft.smoothstep(0.5, 0.7))
paint = mix(paint, "#d3cdb9", rub * 0.3)
material(relief=0.006, tile_size=1.2, base=surface(albedo=mix(paint, "#4a5144", b.gap * 0.75), roughness=0.42 + 0.14 * hair * brushy + 0.2 * b.gap, height=0.9 * b.height + 0.05 * brushy * hair + 0.02 * soft))
