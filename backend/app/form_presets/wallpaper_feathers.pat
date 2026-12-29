# Falling feather wallpaper, 60 cm across: drifting feathers with fine barbs, bars and spots in ice blue, rust and cream on slate blue
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
plume = [
    (0.17, 0.138, -1.175, 0.332, -0.013, 0), (0.364, 0.378, -1.175, 0.325, 0.026, 1), (0.152, 0.618, -1.223, 0.315, 0.015, 2), (0.324, 0.898, -2.353, 0.323, -0.008, 3),
    (0.468, 0.134, -2.288, 0.294, -0.011, 4), (0.644, 0.358, -2.253, 0.331, -0.025, 5), (0.477, 0.604, -0.916, 0.313, 0.019, 6), (0.698, 0.875, -1.739, 0.303, -0.014, 7),
    (0.84, 0.148, -1.565, 0.325, 0.023, 8), (1.022, 0.384, -1.493, 0.286, -0.007, 9), (0.857, 0.622, -1.282, 0.296, 0.005, 10), (0.981, 0.889, -1.069, 0.281, 0.01, 11)]
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#3c4d57"
    for X, Y, A, L, B, K in plume:
        px, py = near(x - X, 1), near(y - Y, 1)
        u, v = px * cos(A) + py * sin(A) + L / 2, py * cos(A) - px * sin(A)
        v -= 4 * B * (u / L) * (u / L - 1)
        t = clamp(u / L, 0, 1)
        q = abs(v)
        s = u - 0.9 * q
        i = floor(s / 0.004)
        w = 0.044 * smoothstep(t, 0.12, 0.35) * (1 - smoothstep(t, 0.7, 1.0) ** 2) * (1 - 0.25 * rnd(i, K * 2 + step(0, v), 121) * step(0.7, rnd(floor(s / 0.03), K, 122)))
        d = min(w - q, L - u)
        n = K % 3
        e = "#9fb6bf"
        if n == 1:
            e = "#c4774d"
        if n == 2:
            e = "#efe7d3"
        b = "#efe7d3"
        if n == 2:
            b = "#4a4440"
        if K % 2 == 0:
            e = mix(e, b, ink(0.006 - abs(near(u - 1.2 * q, 0.034))))
        else:
            e = mix(e, b, ink(0.0055 - hypot(near(u, 0.03), q - 0.016)))
        e = mix(e, "#33343a", 0.4 * smoothstep(abs(s / 0.004 - i - 0.5), 0.25, 0.5))
        c = mix(c, e, ink(d) * (0.75 + 0.25 * step(0.35, t)))
        c = mix(c, "#efe7d3", ink(min(0.0024 * (1.2 - t) - q, min(u + 0.03, L - u))))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=860)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=861)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=862), amount=0.04, freq=4, seed=863)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=864).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0027, tile_size=0.6, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
