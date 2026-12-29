# Nonpareil marbling, 10 cm across: very fine even comb lines, small arches nested one in the other in green, brick, ochre and white
wander = 0.4       # unsteady hand
@pixel(units=1, out="t")
def pull(x, y):
    xx = x + 0.004 * wander * noise(x, y, 0.3, 0.3, 2102)
    a = abs(xx * 11 - floor(xx * 11) - 0.5) * 2
    s = 0.13 * (1 - 2.0 * a ** 0.5)
    t = (y + s + 0.012 * noise(x, y, 0.2, 0.1, 2103)) * 8
    return t - floor(t)
m    = pull()
fine = fbm(freq=110, octaves=4, gain=0.9, seed=2100)
vein = warp(m.t, amount=0.0025, freq=40, octaves=3, seed=2101)
col  = ramp(vein, [(0, "#24493c"), (0.2, "#ece4d0"), (0.29, "#a83a2a"), (0.48, "#ece4d0"), (0.54, "#cf9a3a"), (0.7, "#26262c"), (0.8, "#5f8f7a"), (0.93, "#ece4d0")], interpolation="constant")
material(relief=0.0005, tile_size=0.1, base=surface(albedo=col * (0.86 + 0.22 * fine), roughness=0.46 + 0.14 * fine, height=0.5 + 0.35 * fine))
