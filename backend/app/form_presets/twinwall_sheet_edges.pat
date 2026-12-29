# Twin-wall sheets, stacked edges, 12 cm across: hollow plastic boards seen from the cut end, thin webs between two skins, mixed colours
burr = 0.4         # rough cut
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=8, out="solid id deep")
def ends(x, y):
    y = y + 0.4
    j = floor(y)
    f = y - j
    sh = rnd(j % 8, 1, 154)
    v = x * 1.5 + sh
    i = floor(v)
    a = (v - i - 0.5) / 1.5
    nz = 0.02 * noise(x, y, 0.15, 0.15, 165)
    skin = min(f - 0.04, 0.96 - f) + nz
    web = 0.035 - abs(a + 0.02 * sin(f * 6 + 9 * rnd(i % 12, j % 8, 172))) + nz
    e = max(0.075 - skin, web) if skin > 0 else -1
    dp = smoothstep(min(0.33 - abs(a), skin - 0.07), 0, 0.2)
    return smoothstep(e, -0.01, 0.012) * (skin > 0), 1 + j % 8, dp
p    = ends()
hue  = ramp(tile_random(p.id, seed=181).value, [(0, "#d9dfe0"), (0.35, "#3b78b8"), (0.5, "#cf3b34"), (0.65, "#e8c12f"), (0.8, "#3f9a5b"), (0.9, "#3a3d41")], interpolation="constant")
saw  = aniso_noise(scale=(150, 12), octaves=3, gain=0.8, seed=189)
material(relief=0.035, tile_size=0.12, base=surface(albedo=(mix(hue * (0.42 - 0.27 * p.deep), hue * (0.8 + 0.3 * saw), p.solid)) * (1 - 0.4 * vary * tile_random(p.id, seed=200).value),
    roughness=mix(0.5, 0.36 + 0.3 * burr * saw, p.solid), height=(mix(0.35 - 0.3 * p.deep, 0.92 + 0.06 * burr * saw + 0.02 * tile_random(p.id, seed=207).value, p.solid)) * (0.4 + 1.2 * depth)))
