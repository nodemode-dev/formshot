# Banana leaf wallpaper, 1.1 m across: broad split banana leaves in glossy greens with yellow midribs, bold hotel tropics on blush
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
broad = [
    (0.2, 0.22, -0.9, 0.66, 0.06, 0), (0.72, 0.3, -2.1, 0.64, -0.06, 1), (0.45, 0.62, 0.5, 0.6, 0.05, 2), (0.95, 0.75, -1.3, 0.62, 0.05, 3), (0.25, 0.9, -2.6, 0.6, -0.05, 4),
    (0.68, 0.98, -0.35, 0.6, 0.05, 5)]
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#e8c9b8"
    for X, Y, A, L, B, K in broad:
        px, py = near(x - X, 1), near(y - Y, 1)
        u, v = px * cos(A) + py * sin(A), py * cos(A) - px * sin(A)
        u += L / 2
        v -= 4 * B * (u / L) * (u / L - 1)
        t = clamp(u / L, 0, 1)
        w = 0.155 * (max(4 * t * (1 - t), 0)) ** 0.42 * (1 - 0.3 * t)
        q = abs(v)
        s = u - 0.4 * q
        i = floor(s / 0.05)
        sd = step(0, v)
        cut = step(0.55, rnd(i, K * 2 + sd, 95)) * smoothstep(q / max(w, 0.001), 0.15 + 0.4 * rnd(i, K * 2 + sd, 96), 1)
        d = min(w - q - 0.012 * rnd(i, K * 2 + sd, 97), abs(near(s - 0.025, 0.05)) * 0 + 0.05)
        d = min(d, (0.5 - abs(s / 0.05 - i - 0.5)) * 0.05 - 0.011 * cut + 0.02 * step(cut, 0.01))
        d = min(d, min(u, L - u))
        e = mix("#2c6b46", "#5c9a4e", smoothstep(v, -0.15, 0.15) * 0.7 + 0.3 * rnd(K, 3, 98))
        e = mix(e, "#1d4a35", 0.55 * smoothstep(abs(near(s, 0.0125)), 0.0045, 0.006))
        c = mix(c, "#1d4a35", ink(d + 0.005))
        c = mix(c, e, ink(d))
        c = mix(c, "#d9cf6e", ink(min(0.0075 * (1.15 - t) - q, min(u + 0.06, L - u))))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=223)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=224)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=225), amount=0.04, freq=4, seed=226)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=227).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0037, tile_size=1.1, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.55 + 0.1 * felt - 0.14 * hand - 0.1).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
