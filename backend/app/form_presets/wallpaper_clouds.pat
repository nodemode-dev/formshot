# Engraved cloud wallpaper, 1.2 m across: billowing clouds in old engraving style, curled outlines and hatched shadows on faded blue
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
puffs = [
    (0.08, 0.209, 0.035, 0), (0.137, 0.192, 0.058, 0), (0.193, 0.183, 0.067, 0), (0.25, 0.178, 0.077, 0), (0.307, 0.191, 0.077, 0), (0.363, 0.19, 0.062, 0),
    (0.42, 0.216, 0.035, 0), (0.554, 0.412, 0.04, 1), (0.62, 0.38, 0.071, 1), (0.685, 0.367, 0.088, 1), (0.75, 0.378, 0.089, 1), (0.815, 0.361, 0.083, 1),
    (0.88, 0.388, 0.063, 1), (0.946, 0.416, 0.04, 1), (0.076, 0.698, 0.042, 2), (0.144, 0.665, 0.075, 2), (0.212, 0.651, 0.083, 2), (0.28, 0.632, 0.095, 2),
    (0.348, 0.661, 0.094, 2), (0.416, 0.653, 0.067, 2), (0.484, 0.692, 0.042, 2), (0.619, 0.919, 0.033, 3), (0.672, 0.907, 0.05, 3), (0.726, 0.878, 0.078, 3),
    (0.78, 0.865, 0.075, 3), (0.834, 0.874, 0.066, 3), (0.888, 0.897, 0.052, 3), (0.942, 0.929, 0.033, 3), (-0.102, 0.463, 0.021, 4), (-0.068, 0.454, 0.033, 4),
    (-0.034, 0.437, 0.041, 4), (0, 0.433, 0.046, 4), (0.034, 0.437, 0.048, 4), (0.068, 0.447, 0.035, 4), (0.102, 0.465, 0.021, 4)]
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#9db7bd"
    c = mix(c, "#8aa6ae", 0.6 * ink(0.0009 - abs(near(y + 0.002 * sin(6.28318 * 3 * x), 0.0125))))
    for X, Y, W, K in puffs:
        px, py = near(x - X, 1), near(y - Y, 1)
        d = W - hypot(px, py)
        d = min(d, 0.032 - py)
        c = mix(c, "#4c6470", ink(min(d + 0.0032, 0.2 * W - py)))
        c = mix(c, "#ece7d6", ink(d))
        c = mix(c, "#7e97a0", 0.8 * ink(min(d - 0.003, 0.0019 * smoothstep(py / W, -0.1, 0.7) - abs(near(y + 0.35 * x, 0.0075)))) * step(-0.1 * W, py))
        e = 0.62 * W - hypot(px - 0.12 * W, py + 0.04 * W)
        c = mix(c, "#4c6470", 0.8 * ink(min(0.0011 - abs(e), 0.1 * W - py - 0.6 * px)))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=439)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=440)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=441), amount=0.04, freq=4, seed=442)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=443).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0038, tile_size=1.2, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
