# Aurora, 1000 m across: green curtains of light folded across a starry sky, vertical rays fading up to violet
st1  = scatter(count=1120, size=0.0022, scale=(0.4, 1), softness=1, outline="clean", rough=0, value=(0.1, 0.7), seed=661)
st2  = scatter(count=56, size=0.005, scale=(0.4, 1), softness=1, outline="clean", rough=0, value=(0.6, 1), seed=662)
sta  = max(st1.height, st2.height).pow(2)
stc  = ramp(tile_random(st2.id, seed=663).value, ["#ffd2a0", "#ffffff", "#a8c8ff"])
power = 0.6        # brightness of the aurora
@pixel(units=1, out="g top fold")
def veil(x, y):
    g, tp, fo = 0, 0, 0
    for k in range(4):
        ph = rnd(k, 1, 651)
        c = (k + 0.4 * rnd(k, 2, 651)) / 4
        fx = x + 0.05 * sin(6.28318 * (2 * x + ph))
        b = c + 0.07 * sin(6.28318 * (x + ph)) + 0.045 * sin(6.28318 * (2 * x + 3 * ph)) + 0.02 * noise(x, k + 0.5, 0.14, 1, 652)
        f = b - y
        f -= floor(f)
        L = 0.26 + 0.12 * noise(x, k + 0.2, 0.25, 1, 653)
        ray = 0.5 + 0.5 * noise(fx + 0.03 * f, k * 0.25, 0.012, 1, 654) + 0.35 * noise(fx, k * 0.25 + 0.1, 0.05, 1, 655)
        live = smoothstep(noise(x, k * 0.25, 0.45, 1, 656), -0.55, 0.05)
        if f < L:
            z = smoothstep(f, 0, 0.014) * (1 - f / L) ** 1.8 * (0.3 + 0.9 * ray) * live
            if z > g:
                tp = f / L
            g += z
            fo = max(fo, smoothstep(f, 0.03, 0) * live)
    return g, tp, fo
v    = veil()
soft = fbm(freq=3, octaves=6, gain=0.55, seed=657)
lum  = v.g.clamp(0, 1.3)
hue  = ramp(v.top, [(0, "#a0ffb0"), (0.2, "#30f088"), (0.5, "#20b890"), (0.75, "#6a4ad0"), (1, "#b040b0")])
em   = hue * lum * (0.4 + 2 * power) + stc * sta * 1.2 + mix("#02060c", "#08202a", soft)
col  = mix(mix("#1f242c", "#26343c", soft), hue, (lum * 0.65).clamp())
material(relief=0.008, tile_size=1000, base=surface(albedo=col, roughness=0.9, height=0.4 * lum + 0.1 * soft, emissive=em))
