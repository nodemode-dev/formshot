# Cut and uncut velvet, 40 cm across: tall dark cut pile medallions beside fine looped ribs on a satin ground, garnet furnishing velvet
strokes = 0.5      # light and dark where the pile is brushed
@pixel(units=2, out="cut loop e")
def fig(x, y):
    c, l, ed = 0, 0, 0
    for k in range(2):
        px, py = x - 0.5 - k, y - 0.5 - k
        px, py = px - 2 * round(px / 2), py - 2 * round(py / 2)
        ax = abs(px)
        r, a = hypot(ax, py * 0.8), atan2(py * 0.8, ax)
        lobe = 0.3 + 0.07 * cos(8 * a)
        d1 = lobe - r
        frame = 0.62 - (ax * 1.15 + abs(py) * 0.72 + 0.09 * cos(10 * a) * (r > 0.3))
        petal = 0.03 * cos(8 * a) + 0.13 - r
        c = max(c, d1 > 0 and petal < 0 and abs(d1 - 0.09) > 0.016)
        l = max(l, petal > 0.02 or frame > 0 and d1 < -0.035 and frame < 0.17)
        c = max(c, frame > 0.0 and frame < 0.045)
        ed = max(ed, smoothstep(abs(d1), 0.02, 0.0))
    return c, l * (1 - c), ed
p    = fig()
cut_ = p.cut.blur(0.0012)
lp   = p.loop.blur(0.001)
pl   = pile(count=230, kind="cut", lean=0.3, stray=0.4, clump=0.3, splay=0.4, fibres=8, twist=0.1, uneven=0.3, seed=569)
rib  = waves(shape="sine", freq=(0, 64)) * (0.7 + 0.3 * waves(shape="sine", freq=(64, 0)))
sat  = aniso_noise(scale=(30, 480), octaves=3, gain=0.8, seed=741)
lie  = warp(aniso_noise(scale=(7, 3), octaves=3, gain=0.5, seed=214), amount=0.08, freq=3, octaves=2, seed=39)
deep = mix("#3d0d17", "#8d2437", (0.55 * pl.tone + 0.9 * strokes * (lie - 0.5) + 0.25).clamp())
loopc = mix("#7a2030", "#c25462", rib)
ground = mix("#c78a72", "#e6b79a", sat)
body = mix(mix(ground, loopc, lp), deep, cut_)
material(relief=0.006, tile_size=0.4, base=surface(albedo=body, roughness=mix(mix(0.32 + 0.12 * sat, 0.6, lp), 0.78, cut_), height=0.08 * sat + 0.45 * lp * (0.6 + 0.4 * rib) + cut_ * (0.7 + 0.25 * pl.height)))
