# Saddle stitched leather, 16 cm across: thick bridle leather straps, creased lines and slanting waxed linen stitches, burnished edges
wax = 0.6          # waxed shine
@pixel(units=1, out="body crease thread edge hole")
def strap(x, y):
    v = y * 3
    j = floor(v)
    b = (v - j) / 3
    e = min(b, 1 / 3 - b)
    n = 22
    c = abs(e - 0.045)
    s = x * n + 0.35 * (b > 1 / 6) + (e - 0.045) * 16 * (1 - 2 * (b > 1 / 6))
    f = abs(s - floor(s) - 0.5)
    q = hypot(max(f - 0.24, 0) / n, e - 0.045) 
    hole = smoothstep(hypot((0.5 - f) / n, e - 0.045), 0.0062, 0.0035)
    return smoothstep(e, 0.002, 0.016), smoothstep(abs(e - 0.075), 0.004, 0.0015), sqrt(max(1 - (q / 0.0075) ** 2, 0)), smoothstep(e, 0.014, 0.005), hole
s    = strap()
gr   = worley(scale=120, bend=0.6, seed=2791).border.smoothstep(0, 0.16)
soft = fbm(freq=4, octaves=7, gain=0.6, seed=2792)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=2793)
flaw = scratches(count=40, length=(0.02, 0.12), width=0.0009, angle_spread=180, curve=0.4, seed=2795)
hide = mix("#8f4f26", "#c07a42", 0.5 * soft + 0.3 * gr) * (0.88 + 0.2 * fine)
hide = mix(mix(hide, "#3a1f10", max(s.edge * 0.8, s.crease * 0.6)), "#d9a36b", flaw * 0.4)
yarn = mix("#cbb994", "#efe4c8", fine)
col  = mix(mix(hide, "#1f1712", s.hole * 0.9), yarn, s.thread.smoothstep(0.1, 0.4))
material(relief=0.045, tile_size=0.16, base=surface(albedo=col, roughness=0.62 - 0.38 * wax * (1 - s.thread.smoothstep(0, 0.2)) + 0.1 * fine, height=0.65 * s.body - 0.08 * s.crease + 0.03 * gr + 0.03 * soft - 0.12 * s.hole + 0.17 * s.thread))
