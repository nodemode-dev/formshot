# Tree grate, 1.6 m across: round cast iron grating with rays of slots round a tree pit in brick paving, bark mulch in the middle
rust = 0.55        # rust
grime = 0.35       # dirt
@pixel(units=16, out="part id e hole")
def lay(x, y):
    px, py = x - 8, y - 8
    r = hypot(px, py)
    if r < 1.7:
        return 2, 5, 1.7 - r, 0
    if r < 6.9:
        ang = atan2(py, px) / 6.2831853
        rg = 0
        slot = 9
        for k in range(3):
            r0, r1, n = 2.15 + 1.55 * k, 3.35 + 1.55 * k, 18 + 12 * k
            t = ang * n
            u = abs(t - round(t)) * 6.2831853 / n * r
            m = (r0 + r1) / 2
            slot = min(slot, hypot(u, max(abs(r - m) - (r1 - r0) / 2 + 0.12, 0)) - 0.17)
        q = min(abs(px), abs(py))
        return 1, 6, min(min(q, r - 1.7), 6.9 - r), smoothstep(max(slot, 0.12 - q), 0.03, -0.03)
    j = floor(y)
    i = floor((x + (j % 2)) / 2)
    a, b = x + (j % 2) - 2 * i, y - j
    return 0, 10 + i % 8 + 8 * j, min(min(min(a, 2 - a), min(b, 1 - b)), r - 6.9), 0
w    = lay()
own  = tile_random(w.id, seed=2021).value
d    = fine_detail(id=w.id, size=0.02, specks=0.5, pits=0.4, seed=2022)
soft = fbm(freq=5, octaves=9, gain=0.68, seed=2023)
fg   = fbm(freq=70, octaves=6, gain=0.85, seed=2024)
gap  = w.e.smoothstep(0.08, 0.04)
brk  = ramp(own, ["#7d4a3c", "#94594a", "#6d4238", "#a16b58"]) * (0.5 + d.tone)
r    = (0.6 * soft + 0.45 * fg - 0.72 + 0.6 * rust).smoothstep(0, 0.15)
iron = mix("#3b3d3f" * (0.7 + 0.6 * fg), ramp(fg, ["#5b3422", "#8f5230", "#b87b4a"]), r)
mul  = debris(size=0.05, smallest=0.008, wide=0.3, amount=1, seed=2025)
bark = palette(id=mul.id, colors=["#5a4030", "#7b5a42", "#47362b", "#91704f"], size=0.03, seed=2026) * (0.4 + d.tone)
i1, i2 = (w.part == 1).clamp(), (w.part == 2).clamp()
wall = mix(mix(brk, iron, i1), bark, i2)
wall = mix(wall, "#4a4032", max(0.85 * gap * (1 - i2), 0.5 * grime * soft.smoothstep(0.45, 0.75)))
wall = mix(wall, "#25221e", w.hole)
material(relief=0.025, tile_size=1.6, base=surface(albedo=wall, roughness=mix(0.92, 0.7 + 0.2 * r, i1), height=mix((0.75 + 0.10 * own * (1 - i1)) * (1 - 0.9 * w.hole) - 0.35 * gap, 0.15 + 0.4 * mul.height, i2) + 0.04 * fg * i1 + 0.03 * d.height))
