# Felt meadow, 50 cm across: soft felt shapes sewn down in rolling fields of moss, sage and mustard, blanket stitches, small button flowers
fuzz = 0.5         # hairiness of the felt
w    = worley(scale=4, jitter=0.9, bend=0.15, seed=791)
r, q = tile_random(w.id, seed=792).value, tile_random(w.id, seed=793).value
e    = w.border
@pixel(units=1, out="st")
def sew(x, y):
    d, k = e(x, y), w.id(x, y)
    a = (x * 0.7 + y * 0.9) * 30
    b = (x * 0.9 - y * 0.7) * 30
    gx, gy = e(x + 0.004, y) - e(x - 0.004, y), e(x, y + 0.004) - e(x, y - 0.004)
    n = hypot(gx, gy) + 0.0001
    t = (-gy * x + gx * y) / n * 26
    return smoothstep(abs(t - floor(t) - 0.5), 0.12, 0.06) * smoothstep(d, 0.13, 0.115) * smoothstep(d, 0.0, 0.015)
st   = sew().st
hair = scratches(count=5000, length=(0.01, 0.045), width=0.0012, angle_spread=360, curve=1, profile="round", seed=794)
hair2 = scratches(count=5000, length=(0.01, 0.045), width=0.0012, angle_spread=360, curve=1, profile="round", seed=795)
soft = fbm(freq=12, octaves=5, gain=0.6, seed=796)
hue  = ramp(r, [(0, "#6f8f45"), (0.22, "#93a873"), (0.42, "#c99e38"), (0.6, "#4f7050"), (0.8, "#b8be84")], interpolation="constant")
col  = hue * (0.78 + 0.25 * soft + 0.28 * fuzz * (hair - 0.7 * hair2))
col  = mix(col, "#3a4630", (0.02 - e).smoothstep(0, 0.015) * 0.7)
col  = mix(col, "#efe6cf", st)
b    = scatter(count=26, size=0.03, scale=(0.7, 1), evenness=0.5, profile="dome", softness=0.4, outline="clean", seed=797)
bm   = b.height.smoothstep(0.1, 0.2)
@pixel(units=1, out="hol")
def holes(x, y):
    u, v = abs(b.uv.x - 0.5) * 2, abs(b.uv.y - 0.5) * 2
    return smoothstep(hypot(u - 0.2, v - 0.2), 0.13, 0.08)
ho   = holes().hol * bm
bc   = ramp(tile_random(b.id, seed=798).value, [(0, "#d8553f"), (0.35, "#efe2c0"), (0.65, "#5f86b0")], interpolation="constant")
material(relief=0.035, tile_size=0.5, base=surface(albedo=mix(col, mix(bc, "#33282a", ho * 0.8), bm), roughness=mix(0.92, 0.35, bm), height=mix(0.3 * e.smoothstep(0, 0.12).pow(0.5) + 0.3 * q * e.smoothstep(0, 0.03) + 0.05 * (hair + soft) - 0.1 * st + 0.08 * st, 0.68 + 0.12 * b.height - 0.2 * ho, bm)))
