"""Import settings for the baked maps: GPU compressed with mipmaps, never treated as plain normal maps (blue holds edge wear)."""
import glob,os
D=os.path.abspath(os.path.dirname(os.path.abspath(__file__))+'/../../../assets/models/characters')
for p in glob.glob(D+'/*.png'):
    lim=0 if p.endswith('_nrm.png') else 512  # material weights and shading are soft, half size is enough
    hq='true' if p.endswith('_nrm.png') else 'false'
    open(p+'.import','w').write(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://assets/models/characters/{os.path.basename(p)}"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality={hq}\ncompress/lossy_quality=0.7\ncompress/hdr_compression=1\ncompress/normal_map=2\ncompress/channel_pack=0\nmipmaps/generate=true\nmipmaps/limit=-1\nroughness/mode=0\nroughness/src_normal=""\nprocess/fix_alpha_border=false\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit={lim}\ndetect_3d/compress_to=0\n')
