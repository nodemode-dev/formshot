# Kerf-cut plywood, 24 cm across: rows of staggered laser slits that let stiff birch ply bend like cloth, scorched brown edges
scorch= 0.5  # burnt edges of the cuts
stretch_= 0.35  # how far the slits stand open
@pixel(units=20, out="d")
def slits(x, y):
    i = floor(x)
    u = x - i - 0.5
    v = y / 5 + 0.5 * (i % 2)
    f = (v - floor(v) - 0.5) * 5
    w = 0.09 + 0.3 * stretch_ * max(1 - (f / 2.1) ** 2, 0)
    return hypot(u, max(abs(f) - 2.05, 0)) - w
s    = slits()
cut  = s.d.smoothstep(0.02, -0.02)
burn = s.d.smoothstep(0.16, 0) * (1 - cut)
w    = wood_grain(ring_scale=4, ring_warp=0.7, ring_strength=0.45, fiber_scale=240, fiber_strength=0.4, knots=0.06, checks=0, direction="y", seed=1830)
d    = fine_detail(size=0.02, specks=0.3, pits=0.1, seed=7276)
wood = ramp(w.grain, [(0, "#c69f6b"), (0.5, "#dcbd8b"), (1, "#ecd6ac")]) * (0.8 + 0.4 * d.tone)
wood = mix(wood, "#54341d", (burn * (0.3 + 1.0 * scorch)).clamp())
material(relief=0.012, tile_size=0.24, base=surface(albedo=mix(wood, "#2e2621", cut), roughness=0.6 + 0.15 * burn, height=(1 - cut) * (0.85 + 0.08 * w.height - 0.05 * burn)))
