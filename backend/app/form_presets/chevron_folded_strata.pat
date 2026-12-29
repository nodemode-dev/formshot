# Chevron folds, 8 m across: zigzag folded rock layers with sharp hinges, pale chert ribs and dark mudstone between
weather_ = 0.55    # how far the hard ribs stand out
@pixel(units=1, out="band rib hinge")
def folds(x, y):
    X = x + 0.03 * noise(x, y, 0.5, 0.5, 171) + 0.12 * noise(x * 0 + 0.5, y, 0.5, 0.5, 172)
    a = X * 3
    t = abs(a - round(a)) * 2
    t = t + 0.03 * cos(6.2832 * a)
    p = (y + 0.012 * fbm(x, y, 0.15, 0.15, 173)) * 17 + 3.1 * t
    k = floor(p)
    f = p - k
    m = k % 17
    w = 0.45 + 0.4 * rnd(m, 1, 174)
    return rnd(m, 2, 174), smoothstep(f, 0, 0.1) * smoothstep(f, w, w - 0.1) * (0.6 + 0.4 * rnd(m, 3, 174)), max(smoothstep(t, 0.09, 0), smoothstep(t, 0.91, 1.0))
s    = folds()
joint = fractures(mode="network", scale=17, width=0.0028, wiggle=0.25, branches=0.5, seed=175)
d    = fine_detail(size=0.02, specks=0.4, pits=0.35, cracks=0.4, seed=176)
soft = fbm(freq=5, octaves=8, gain=0.68, seed=177)
hard = ramp(s.band, ["#b9a68b", "#d1c3a8", "#a88468", "#c2b5a2", "#94705c"])
mud  = ramp(s.band, ["#574c47", "#6b5a50", "#4b4746"])
col  = mix(mud, hard, s.rib.smoothstep(0.1, 0.5)) * (0.52 + 0.95 * d.tone)
col  = mix(col, "#3c342f", joint.depth * 0.6 * s.rib)
col  = mix(col, "#a45f37", (soft - 0.6).smoothstep(0, 0.12) * 0.4)
material(relief=0.03, tile_size=8, base=surface(albedo=col, roughness=0.92, height=(0.3 + 0.9 * weather_) * s.rib + 0.25 * soft - 0.25 * joint.depth * s.rib - 0.12 * s.hinge + 0.09 * d.height))
