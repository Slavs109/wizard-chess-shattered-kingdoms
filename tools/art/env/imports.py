"""Godot import settings for the environment assets: GPU compression, mipmaps, normal map flag. Run before `godot --import`."""
import glob, os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../..')
def write(p, vram, mip, normal=0):
    q = p + '.import'; keep = ''
    if os.path.exists(q):
        keep = '\n'.join(l for l in open(q).read().splitlines() if l.startswith('uid='))
    rel = 'res://' + os.path.relpath(p, R)
    open(q, 'w').write(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n{keep}\n\n[deps]\n\nsource_file="{rel}"\n\n[params]\n\ncompress/mode={vram}\ncompress/high_quality=false\ncompress/lossy_quality=0.85\ncompress/hdr_compression=1\ncompress/normal_map={normal}\ncompress/channel_pack=0\nmipmaps/generate={"true" if mip else "false"}\nmipmaps/limit=-1\nroughness/mode=0\nroughness/src_normal=""\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=0\n')
for p in sorted(glob.glob(R + '/assets/textures/*.png')): write(p, 2, True, 1 if p.endswith('_normal.png') else 2)
for p in sorted(glob.glob(R + '/assets/env/*.png')): write(p, 1 if 'map_' in p else (0 if 'dot' in p or 'leaf' in p else 2), 'map_' not in p, 2)
