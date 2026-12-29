# Lavender field, 3 m across: round purple hedges in straight rows, thousands of spikes leaning out over pale stony paths
full = 0.6         # how far the rows have closed
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=30, out="h id tip")
def spikes(x, y):
    best, me, ti = 0, 0, 0
    for lay in range(2):
        for m in range(3):
            for n in range(3):
                i, j = floor(x) + m - 1, floor(y) + n - 1
                a, b = (i + 30) % 30, (j + 30) % 30
                s = 2160 + 10 * lay
                cx, cy = i + rnd(a, b, s), j + rnd(a, b, s + 1)
                row = floor(cy / 10)
                mid = (cy - 10 * row - 5 + 0.7 * noise(cx, cy, 5, 5, 2175)) / (3.4 + 1.3 * full)
                if abs(mid) < 1:
                    out = 1.2 * mid + 0.7 * (rnd(a, b, s + 2) - 0.5)
                    lean = rnd(a, b, s + 3) - 0.5
                    dx, dy = x - cx, y - cy
                    n1 = max(hypot(lean, out), 0.05)
                    u, v = (dx * lean + dy * out) / n1, (dy * lean - dx * out) / n1
                    ln = 0.35 + 0.65 * abs(mid)
                    q = u / ln
                    w = 0.15 + 0.05 * sin(q * 14)
                    if q > -1 and q < 1 and abs(v) < w * sqrt(1 - q * q * q * q):
                        z = 0.15 + 0.75 * sqrt(1 - mid * mid) + 0.12 * q * (1 - abs(mid)) + 0.1 * rnd(a, b, s + 4) + 0.06 * lay - 1.2 * v * v
                        if z > best:
                            best, me, ti = z, 1 + a + 30 * b + 900 * lay, 0.5 + 0.5 * q
    return best, me, ti
f    = spikes()
r    = tile_random(f.id, seed=2181).value
d    = fine_detail(size=0.02, specks=0.45, pits=0.3, seed=2183)
st   = rocks(size=0.018, smallest=0.003, amount=0.6, seed=2184)
soil = palette(id=st.id, colors=[(0, "#9d8a6d"), (0.5, "#b8a587"), (1, "#84725a")], size=0.05, seed=2185) * (0.5 + 0.75 * d.tone)
col  = mix("#6f8260", ramp(r, [(0, "#5b4a94"), (0.5, "#7a63b4"), (1, "#9c86cc")]), f.tip.smoothstep(0.15, 0.4)) * (0.65 + 0.5 * f.h) * (0.7 + 0.5 * d.tone)
on   = f.h.smoothstep(0.05, 0.12)
material(relief=0.17 * (0.5 + depth), tile_size=3, base=surface(albedo=mix(soil, col, on), roughness=mix(0.95, 0.75, on), height=mix(0.05 * st.height, f.h, on)), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
