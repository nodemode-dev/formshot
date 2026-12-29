# Portal, 1.6 m across: whirling arms of violet and cyan light drawn into a white eye, thin sparks flung outward, dark smoky corners
glow = 0.6         # brightness
arms = 5           # arms of the whirl (3 to 9)
@pixel(units=1, out="f r g")
def whirl(x, y):
    px, py = x - 0.5, y - 0.5
    r, a = hypot(px, py), atan2(py, px)
    f = 0.5 + 0.5 * cos(a * arms + 9.0 * log(r + 0.04) + 2.2 * noise(x, y, 0.22, 0.22, 971))
    g = 0.5 + 0.5 * cos(a * arms * 2 + 14 * log(r + 0.05) + 3.0 * noise(x, y, 0.12, 0.12, 972))
    ed = max(abs(px), abs(py)) * 2
    k = smoothstep(r, 0.5, 0.3)
    return f * k, r, g * k
s    = whirl()
soft = fbm(freq=6, octaves=6, gain=0.6, seed=973)
wis  = warp(fbm(freq=9, octaves=5, gain=0.6, mode="ridged", seed=974), amount=0.06, freq=4, octaves=3, seed=975)
v    = (0.55 * s.f + 0.3 * s.g * (0.5 + soft) + 0.25 * wis * (0.5 - s.r).smoothstep(0, 0.3) + (0.13 - s.r).smoothstep(0, 0.13)).clamp()
col  = ramp(v, [(0, "#26204a"), (0.25, "#3a2f8a"), (0.5, "#6a48d0"), (0.7, "#4fa0ea"), (0.88, "#a0e8f4"), (1, "#f0f0ee")])
sp   = scatter(count=300, size=0.004, scale=(0.2, 1), softness=1, outline="clean", seed=976)
em   = ramp(v, [(0, "#05030f"), (0.3, "#24108a"), (0.6, "#6a3af0"), (0.8, "#3fb8ff"), (1, "#e8fbff")])
material(relief=0.03, tile_size=1.6, base=surface(albedo=mix(col, "#efeaf0", sp.height.smoothstep(0.3, 0.7)), roughness=0.2 + 0.2 * soft, height=0.55 * v + 0.25 * s.r + 0.05 * wis, emissive=(em * 2.6 * v + "#bfe0ff" * sp.height * 2) * glow))
