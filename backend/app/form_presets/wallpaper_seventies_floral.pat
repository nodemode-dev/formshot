# 1970s big flower wallpaper, 70 cm across: huge round flowers in ringed petals, orange, brown and mustard, small flowers in the gaps
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@pixel(units=2, out="color")
def drawn(x, y):
    c = "#e9d7a8"
    for k in range(2):
        px, py = near(x - k, 2), near(y - k, 2)
        c = mix(c, "#6b3a20", ink(bloom(px, py, 0.98, 8, 0.2, 0)))
        c = mix(c, "#d9652b", ink(bloom(px, py, 0.88, 8, 0.2, 0)))
        c = mix(c, "#eda63c", ink(bloom(px, py, 0.7, 8, 0.24, 0)))
        c = mix(c, "#6b3a20", ink(bloom(px, py, 0.52, 8, 0.26, 0.3927)))
        c = mix(c, "#ecdcb0", ink(bloom(px, py, 0.45, 8, 0.26, 0.3927)))
        c = mix(c, "#b5441f", ink(0.27 - hypot(px, py)))
        c = mix(c, "#eda63c", ink(0.18 - hypot(px, py)))
        c = mix(c, "#6b3a20", ink(0.08 - hypot(px, py)))
        px, py = near(x - k, 2), near(y - k - 1, 2)
        c = mix(c, "#8a7a2c", ink(bloom(px, py, 0.4, 6, 0.3, 0.2)))
        c = mix(c, "#ecdcb0", ink(bloom(px, py, 0.28, 6, 0.3, 0.2)))
        c = mix(c, "#6b3a20", ink(0.1 - hypot(px, py)))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=485)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=486)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=487), amount=0.04, freq=4, seed=488)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=489).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0029, tile_size=0.7, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.68 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
