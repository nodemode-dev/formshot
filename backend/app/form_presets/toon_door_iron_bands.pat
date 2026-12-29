# Toon dungeon door, 1.6 m across: heavy upright oak boards crossed by hammered iron straps, fat square studs, scuffed edges
rust = 0.25        # rust on the iron
b    = planks(count=(6, 1), direction="y", joints=False, gap=0.008, bevel=0.014, height_var=0.3, wear=0.3, seed=481)
@pixel(units=6, out="iron stud edge_ grain")
def straps(x, y):
    f = (y / 3 - floor(y / 3)) * 3 - 1.5
    wob = 0.03 * noise(x, y, 0.7, 0.7, 482)
    d = 0.42 - abs(f) + wob
    q = x - floor(x) - 0.5
    st = max(abs(q), abs(f))
    g = x * 5 + 0.45 * noise(x, y, 0.8, 2.5, 484)
    gr = smoothstep(abs(g - floor(g) - 0.5), 0.12, 0.05) * smoothstep(noise(x, y, 0.4, 1.4, 485), -0.2, 0.1)
    return smoothstep(d, 0, 0.03), smoothstep(st, 0.21, 0.12), smoothstep(d, 0.12, 0.07) * smoothstep(d, 0.01, 0.03), gr
s    = straps()
r    = tile_random(b.id, seed=486).value
brush = warp(fbm(freq=10, octaves=3, gain=0.45, seed=487), amount=0.03, freq=8, seed=488)
wood = ramp(r, [(0, "#8a5a36"), (0.3, "#9c6a40"), (0.65, "#7a4e30")], interpolation="constant")
wood = mix(wood * 0.86, wood * 1.12, brush.smoothstep(0.47, 0.53))
wood = mix(mix(wood, "#4f3022", s.grain * 0.8), "#c08a56", b.edge.smoothstep(0.03, 0.1) * (1 - b.edge.smoothstep(0.2, 0.35)) * 0.6)
wood = mix(wood, "#2f2019", b.gap)
dent = worley(scale=22, bend=0.2, seed=489).f1.smoothstep(0.1, 0.7)
iron = mix("#5c626e", "#7b8492", (0.6 * dent + 0.5 * brush).smoothstep(0.5, 0.56))
iron = mix(mix(iron, "#aab4c0", max(s.edge_, s.stud.smoothstep(0.5, 0.6) * (1 - s.stud.smoothstep(0.9, 0.95)))), "#a4592f", (brush + 0.35 * rust - 0.74).smoothstep(0, 0.02) * 0.6)
material(relief=0.05, tile_size=1.6, base=surface(albedo=mix(wood, iron, s.iron), roughness=mix(0.8, 0.48, s.iron), height=mix(0.5 * b.height - 0.08 * s.grain, 0.68 + 0.05 * dent + 0.28 * s.stud, s.iron)))
