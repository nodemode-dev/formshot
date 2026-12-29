# Rough tweed, 20 cm across: a herringbone of heather brown and moss wool, flecks of orange and blue spun into the yarn
flecks = 0.5       # coloured flecks in the wool
@pixel(units=64, out="height id across tone")
def herring(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    k = i % 16
    if k >= 8:
        k = 15 - k
    up = (j + k) % 4
    warp_top = up < 2
    if warp_top:
        h = sqrt(max(1 - ((a - 0.5) / 0.56) ** 2, 0)) * (0.75 + 0.25 * sin(3.1416 * (up + b) / 2))
        return h, 1 + i, 0, 0.5 + 0.5 * noise(x, y, 0.2, 0.7, 3)
    h = sqrt(max(1 - ((b - 0.5) / 0.56) ** 2, 0)) * 0.85
    return h, 101 + j, 1, 0.5 + 0.5 * noise(x, y, 0.7, 0.2, 4)
w    = herring()
r    = tile_random(w.id, seed=2).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=3)
hair = scratches(count=1600, length=(0.01, 0.04), width=0.001, angle_spread=180, curve=0.9, seed=4)
nep  = scatter(count=int(900 * flecks), size=0.006, scale=(0.4, 1), rough=0.9, profile="flat", seed=5)
who  = tile_random(nep.id, seed=6).value
brown = mix("#4b3a2b", "#8c7355", 0.5 * w.tone + 0.5 * fuzz)
moss = mix("#5c5f41", "#a5a27c", 0.5 * w.tone + 0.5 * fuzz)
cloth = mix(brown, moss, w.across) * (0.62 + 0.4 * w.height + 0.15 * r)
spot = ramp(who, [(0, "#b8622c"), (0.35, "#4c6b86"), (0.6, "#c9a24a"), (0.8, "#7d3040")], interpolation="constant")
cloth = mix(cloth, spot, nep.height.smoothstep(0.3, 0.6) * 0.75)
material(relief=0.011, tile_size=0.2, base=surface(albedo=mix(cloth, "#b3a588", hair * 0.4), roughness=0.94, height=0.7 * w.height + 0.2 * fuzz + 0.12 * hair))
