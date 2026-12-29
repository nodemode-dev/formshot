# Dichroic glass, 12 cm across: foil-bright flakes that turn from magenta to cyan and gold, melted into black glass
flash = 0.6        # share of bright flakes
gloss = 0.5        # how glossy it is
w    = worley(scale=11, bend=0.8, stretch=1, seed=91)
v    = worley(scale=26, bend=0.7, seed=99)
@pixel(units=1, out="tilt")
def lean(x, y):
    r, q = rnd(w.id * 991, 1, 3), rnd(v.id * 977, 2, 3)
    a = 6.2832 * r
    return 0.5 + 0.28 * sin(6.2832 * (x * round(4.6 * cos(a)) + y * round(4.6 * sin(a))) + 6 * q) + 0.35 * (q - 0.5) + 0.12 * noise(x, y, 0.05, 0.05, 110)
p    = lean()
r    = tile_random(w.id, seed=117).value
on   = (r - 1 + flash + 0.1).smoothstep(0, 0.02) * w.border.smoothstep(0.015, 0.05)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=126)
wrin = warp(fbm(freq=26, octaves=4, gain=0.6, mode="ridged", seed=134), amount=0.02, seed=145)
hue  = ramp((p.tilt + 0.2 * (wrin - 0.4)).clamp(), [(0, "#3a2fa8"), (0.18, "#1f7fd0"), (0.36, "#2fc3c0"), (0.52, "#a6d85a"), (0.66, "#f0c040"), (0.8, "#ee6a52"), (1, "#c93aa8")])
material(relief=0.006, tile_size=0.12, base=surface(albedo=mix(mix("#1f1e26", "#322f3d", soft), hue * (0.75 + 0.4 * wrin), on),
    roughness=((0.05 + 0.12 * on * wrin) * (1.5 - gloss)).clamp(0.02, 1), height=0.4 + 0.3 * on * (0.6 + 0.4 * w.border.smoothstep(0, 0.3)) + 0.1 * wrin * on + 0.12 * soft))
