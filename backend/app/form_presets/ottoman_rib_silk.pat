# Ottoman, 8 cm across: broad round ribs with a thin one after each, running across, heavy lustrous silk and wool in cardinal red
crisp = 0.6        # sharpness of the ribs
@pixel(units=39, out="t id side")
def rib(x, y):
    v = y % 3
    v2 = y + 0.03 * noise(x, y, 5, 1, 891)
    j = floor(v2 / 3)
    f = v2 - 3 * j
    if f < 2.2:
        return sqrt(max(1 - ((f - 1.1) / 1.12) ** 2, 0)), 1 + j % 13, 0
    return 0.55 * sqrt(max(1 - ((f - 2.6) / 0.42) ** 2, 0)), 11 + j % 13, 1
p    = rib()
r    = tile_random(p.id, seed=777).value
warp_ = aniso_noise(scale=(420, 60), octaves=3, gain=0.8, seed=327)
grain = waves(shape="sine", freq=(64, 0)) * 0.5 + 0.5 * warp_
fine = fbm(freq=128, octaves=4, gain=1.0, seed=162)
soft = fbm(freq=4, octaves=5, gain=0.6, seed=362)
body = mix("#6b1420", "#b23540", (0.5 * p.t + 0.3 * warp_ + 0.12 * r + 0.1 * soft).clamp()) * (0.92 + 0.14 * fine)

material(relief=0.008, tile_size=0.08, base=surface(albedo=body, roughness=0.46 + 0.22 * warp_ + 0.2 * (1 - p.t), height=(0.8 + 0.2 * r) * p.t.pow(1.6 - 1.2 * crisp) + 0.2 * grain + 0.05 * fine))
