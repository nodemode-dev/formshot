# Crystal circuits, 30 cm across: clear mint crystal plate with traces of light running at sixty degrees inside, bright junctions, cleavage steps
glow = 0.6         # light in the traces
@pixel(units=12, out="tr nod")
def paths(x, y):
    tr, nod = 9, 9
    sy = 0.8660254 * 14 / 12.1243
    yy = y * 14 / 12
    j0 = floor(yy)
    for n in range(3):
        j = j0 + n - 1
        o = 0.5 * (j % 2)
        i0 = floor(x - o)
        for m in range(3):
            i = i0 + m - 1
            a, b = i % 12, j % 14
            cx, cy = i + o, j
            k = rnd(floor(a / 3), b, 1401)
            px, py = x - cx, (yy - cy) * 0.857
            if k > 0.45:
                d, t = line(px, py, 0, 0, 1, 0)
                tr = min(tr, d)
            if rnd(a, floor(b / 2), 1402) > 0.6:
                d, t = line(px, py, 0, 0, 0.5, 0.857)
                tr = min(tr, d)
            if rnd(a, floor((b + 1) / 2), 1403) > 0.68:
                d, t = line(px, py, 0, 0, -0.5, 0.857)
                tr = min(tr, d)
            if rnd(a, b, 1404) > 0.8:
                nod = min(nod, hypot(px, py))
    return tr, nod
s    = paths()
f    = fbm(freq=4, octaves=2, seed=1405)
cl   = worley(scale=4, metric="manhattan", bend=0, seed=1406)
r    = tile_random(cl.id, seed=1407).value
flaw = warp(fbm(freq=6, octaves=6, gain=0.6, mode="ridged", seed=1408), amount=0.05, freq=5, seed=1409).smoothstep(0.7, 1)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=1410)
ln   = (0.075 - s.tr).smoothstep(0, 0.05)
hal  = (0.35 - s.tr).smoothstep(0, 0.35).pow(2)
nd   = (0.2 - s.nod).smoothstep(0, 0.06)
v    = max(ln, nd)
pul  = fbm(freq=6, octaves=2, seed=1411)
col  = mix(mix("#4f9a8c", "#a8dcc8", 0.5 * r + 0.5 * soft), "#dff0e6", flaw * 0.6)
material(relief=0.02, tile_size=0.3, base=surface(albedo=mix(col, "#efeedd", v), roughness=0.06 + 0.1 * soft + 0.15 * flaw, height=0.4 + 0.35 * r + 0.1 * f + 0.05 * v - 0.05 * flaw, emissive=("#ffd060" * v * 3 * (0.4 + pul) + "#40e0b0" * hal * 0.5) * glow))
