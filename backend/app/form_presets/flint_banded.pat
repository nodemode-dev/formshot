# Banded flint, 20 cm across: grey flint with cream and smoke stripes that run round it like the lines of a map

lines_ = 9         # stripes (5 to 16)
hill = warp(fbm(freq=2, octaves=2, gain=0.4, seed=861), amount=0.09, freq=5, octaves=2, seed=862)
t = hill * lines_ * 2
@pixel(units=32, out="tone thin")
def stripes(x, y, t):
    return noise(t, 3.3, 0.55, 32, 863), noise(t, 9.1, 0.16, 32, 864)
s = stripes(t)
cloud = fbm(freq=9, octaves=6, gain=0.6, seed=865)
rind = colonies(size=0.09, amount=0.16, lobes=0.6, edge=0.5, rim_width=0.02, seed=866)
d = fine_detail(size=0.015, specks=0.25, pits=0.05, seed=867)
flint = ramp(0.5 + 0.45 * s.tone + 0.16 * s.thin + 0.12 * (cloud - 0.5), [(0.12, "#3c3d40"), (0.38, "#5f6163"), (0.55, "#8f8f8b"), (0.75, "#c6c0b2"), (0.95, "#e2dccd")])
stone = mix(flint, "#e6dfd0", rind.mask * (0.6 + 0.4 * rind.height)) * (0.72 + 0.56 * d.tone)
material(relief=0.002, tile_size=0.2, base=surface(albedo=stone, roughness=mix(0.14, 0.75, rind.mask) + 0.08 * d.tone, height=0.5 + 0.08 * d.height + 0.18 * rind.height * rind.mask))
