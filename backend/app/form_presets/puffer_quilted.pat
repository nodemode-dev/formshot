# Quilted puffer jacket, 60 cm across: glossy olive nylon over down, puckered seams, soft wrinkles running from the stitches
loft = 0.7         # fullness of the down
@pixel(units=6, out="dome seam near")
def baffle(x, y):
    v = y + 0.04 * noise(x, y, 0.5, 0.5, 2)
    j = floor(v)
    f = v - j - 0.5
    e = 0.5 - abs(f)
    return (1 - (abs(f) * 2) ** 2.4), smoothstep(e, 0.035, 0.012), smoothstep(e, 0.4, 0.03)
b    = baffle()
pull = 1 - abs(2 * aniso_noise(scale=(34, 7), octaves=4, gain=0.6, seed=3) - 1)
lump = fbm(freq=6, octaves=4, gain=0.5, seed=4)
stitch = b.seam * waves(shape="square", freq=(64, 0)).blur(0.001)
yarn = fbm(freq=128, octaves=4, gain=1.0, seed=5)
col  = mix("#4b5232", "#727b4d", 0.4 * lump + 0.3 * b.dome + 0.25 * yarn)
h    = loft * b.dome.pow(0.6) * (0.82 + 0.3 * lump) + 0.14 * pull * b.near
material(relief=0.075, tile_size=0.6, base=surface(albedo=mix(col, "#9ba271", stitch * 0.7), roughness=0.34 + 0.1 * yarn + 0.15 * b.seam, height=h + 0.02 * stitch))
