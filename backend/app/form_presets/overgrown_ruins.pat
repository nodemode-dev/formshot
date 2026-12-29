# Overgrown ruins, 2.5 m across: tumbled temple blocks with a carved wave border, thick creepers climbing across, moss on every ledge
growth = 0.5       # how much has grown over
t    = masonry(count=(4, 7), wear=0.75, mortar=0.25, uneven=0.7, course_var=0.4, length_var=0.4, seed=1041)
@pixel(units=8, out="cut")
def border(x, y):
    f = y - 8 * floor(y / 8)
    if f > 3.4 and f < 4.6:
        i = floor(x)
        u, v = x - i - 0.5, f - 4.0
        r, a = hypot(u, v), atan2(v, u)
        q = r * 5.2 + a / 6.2832
        c = smoothstep(abs(q - floor(q) - 0.5), 0.28, 0.16) * smoothstep(r, 0.5, 0.42)
        return max(c, smoothstep(abs(abs(v) - 0.54), 0.05, 0.02))
    return 0
c    = border()
d    = fine_detail(id=t.id, size=0.04, specks=0.4, pits=0.5, cracks=0.3, seed=1042)
w    = weather(t.height, id=t.id, amount=0.7, seed=1043)
st   = palette(id=t.id, colors=[(0, "#8d8674"), (0.5, "#a0967e"), (0.8, "#77756a"), (1, "#8a7a60")], size=0.15, seed=1044) * (0.5 + d.tone)
st   = mix(mix(st, "#45443a", w.grime * 0.6), "#4a4436", c.cut * 0.5)
hs   = t.height - 0.35 * c.cut + 0.1 * d.height
ledge = (hs.offset(shift=(0, 0.012)) - hs).smoothstep(-0.3, 0.05)
z    = fbm(freq=3, octaves=6, gain=0.6, seed=1045)
mm   = ((1 - t.height) * 0.6 + z - 0.95 + 0.4 * growth).smoothstep(0, 0.08)
v    = plants(habit="creeper", density=z.smoothstep(0.62 - 0.3 * growth, 0.7), count=60, size=0.11, leaf=0.022, leaves=1, dead=0.1, seed=1046)
vm   = v.height.smoothstep(0.02, 0.06)
vc   = mix("#36592c", "#7a9c46", (tile_random(v.id, seed=1047).value * 0.6 + 0.5 * v.height).clamp()) * (0.7 + 0.5 * d.tone)
moss = mix("#4a5a26", "#7c8a3a", d.tone)
material(relief=0.045, tile_size=2.5, base=surface(albedo=mix(mix(st, moss, mm * 0.9), vc, vm), roughness=mix(0.88, 0.6, vm), height=max(hs * 0.7 + 0.06 * mm + 0 * ledge, vm * (0.55 + 0.4 * v.height))))
