# Devore velvet, 50 cm across: velvet fern fronds left standing on sheer burnt-out georgette, ink green over pale mist
sheer = 0.5        # how clear the ground is
@pixel(units=2, out="leaf")
def fern(x, y):
    best = 0
    for k in range(2):
        px, py = x - 0.5 - k, y - 0.5 - k
        px, py = px - 2 * round(px / 2), py - 2 * round(py / 2)
        s = 1 - 2 * k
        px = px * s - 0.16 * sin(2.2 * py)
        t = (py + 0.85) / 1.7
        if t > 0 and t < 1:
            best = max(best, abs(px) < 0.012)
            ln = 0.5 * sin(3.1416 * min(t * 1.1 + 0.08, 1)) + 0.02
            for m in range(2):
                sd = 1 - 2 * m
                u = px * sd
                if u > 0:
                    q = (py + 0.75 * u) * 8.5 + 0.5 * m
                    f = q - floor(q) - 0.5
                    w_ = 0.36 * sqrt(max(1 - (u / ln) ** 2, 0)) * smoothstep(u, 0, 0.03)
                    tooth = 0.09 * abs(sin(u * 60))
                    best = max(best, u < ln and abs(f) < w_ - tooth)
    return best
p    = fern()
on   = p.leaf.blur(0.0013)
pl   = pile(count=240, kind="cut", lean=0.35, stray=0.5, clump=0.35, splay=0.5, fibres=8, twist=0.1, uneven=0.4, seed=533)
gx, gy = aniso_noise(scale=(480, 40), octaves=2, gain=0.8, seed=627), aniso_noise(scale=(40, 480), octaves=2, gain=0.8, seed=859)
drape = warp(waves(shape="sine", freq=(2, 1)), amount=0.12, freq=2, octaves=2, seed=119)
lie  = fbm(freq=5, octaves=4, gain=0.55, seed=798)
net  = mix("#8ea39c", "#c6d2cb", (0.35 * gx + 0.35 * gy + 0.4 * drape).clamp()) * (1 - 0.35 * sheer * (1 - drape))
fur  = mix("#16332c", "#3f7a68", (0.6 * pl.tone + 0.7 * (lie - 0.5) + 0.2).clamp())
material(relief=0.014, tile_size=0.5, base=surface(albedo=mix(net, fur, on), roughness=mix(0.55 + 0.1 * gx, 0.78, on), height=0.7 * drape + 0.02 * (gx + gy) + 0.2 * on * (0.7 + 0.3 * pl.height)))
