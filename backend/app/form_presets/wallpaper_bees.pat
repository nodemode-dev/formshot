# Bee wallpaper, 50 cm across: honey bees with pale wings and dotted looping flight paths on warm honey yellow
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def oval(px, py, a, l, w):                   # ellipse round 0, 0, half length l, half width w
    u, v = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
    return (1 - hypot(u / l, v / w)) * min(l, w)
@helper
def bend(d, slope):                          # distance to a curve from its height and its slope
    return abs(d) / sqrt(1 + slope * slope)
@helper
def frond(px, py, a, l, w, b):               # leaf along angle a that bows sideways by b: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    v -= 4 * b * u * u
    return 5.2 * w * u * max(1 - u, 0) ** 0.75 - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@pixel(units=2, out="color")
def drawn(x, y):
    c = "#e3b95a"
    for k in range(4):
        X, Y = 0.5 + (k % 2), 0.5 * (k % 2) + floor(k / 2) + 0.25
        A = -1.0 + 0.9 * rnd(k, 1, 133) + 1.6 * (k % 2)
        px, py = near(x - X, 2), near(y - Y, 2)
        u, v = px * cos(A) + py * sin(A), py * cos(A) - px * sin(A)
        r = hypot(u + 0.42, v - 0.0)
        th = atan2(v, u + 0.42)
        e = v - 0.13 * sin((u + 0.2) * 9) * smoothstep(u, -0.2, -0.45)
        s = near(u, 0.045)
        c = mix(c, "#8a5a24", ink(min(0.011 - hypot(s, bend(e, 1.1 * cos((u + 0.2) * 9) * step(u, -0.2))), min(-0.2 - u, u + 0.72))))
        w = abs(v)
        d, z = frond(u - 0.05, w - 0.03, 2.0, 0.27, 0.06, 0.02)
        c = mix(c, "#7d6a4a", ink(d + 0.008))
        c = mix(c, "#f0ead4", ink(d))
        c = mix(c, "#b9a67a", ink(min(d, 0.004 - abs(z))))
        d, z = frond(u - 0.02, w - 0.03, 2.5, 0.19, 0.04, 0.02)
        c = mix(c, "#7d6a4a", ink(d + 0.007))
        c = mix(c, "#f0ead4", ink(d))
        b = oval(u + 0.07, v, 0, 0.13, 0.062)
        c = mix(c, "#33271f", ink(b))
        c = mix(c, "#d9922e", ink(min(b - 0.004, 0.014 - abs(near(u + 0.03, 0.05)))))
        c = mix(c, "#6b4a26", ink(0.055 - hypot(u - 0.06, v)))
        c = mix(c, "#33271f", ink(0.036 - hypot(u - 0.125, v)))
        c = mix(c, "#33271f", ink(0.006 - bend(w - 0.02 - 2.5 * (u - 0.15) ** 2 * 3, 1) - 9 * step(u, 0.14) - 9 * step(0.21, u)))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=272)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=273)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=274), amount=0.04, freq=4, seed=275)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=276).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0025, tile_size=0.5, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
