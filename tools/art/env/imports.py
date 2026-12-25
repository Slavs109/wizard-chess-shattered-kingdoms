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
# Automatic LODs ignore vertex colours and would throw away the baked occlusion on flat floors, so they are off.
for p in sorted(glob.glob(R + '/assets/models/arenas/*.glb') + glob.glob(R + '/assets/models/boards/*.glb')):
    q = p + '.import'; keep = ''
    if os.path.exists(q): keep = '\n'.join(l for l in open(q).read().splitlines() if l.startswith('uid='))
    open(q, 'w').write(f'[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n{keep}\n\n[deps]\n\nsource_file="res://{os.path.relpath(p, R)}"\n\n[params]\n\nnodes/root_type=""\nnodes/root_name=""\nnodes/apply_root_scale=true\nnodes/root_scale=1.0\nmeshes/ensure_tangents=true\nmeshes/generate_lods=false\nmeshes/create_shadow_meshes=true\nmeshes/light_baking=0\nmeshes/lightmap_texel_size=0.2\nmeshes/force_disable_compression=false\nskins/use_named_skins=true\nanimation/import=false\nanimation/fps=30\nanimation/trimming=false\nanimation/remove_immutable_tracks=true\nimport_script/path=""\n_subresources={{}}\ngltf/naming_version=1\ngltf/embedded_image_handling=0\n')
