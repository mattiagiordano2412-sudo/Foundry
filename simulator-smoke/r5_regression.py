"""Deterministic source-order, viewport, memory and diagnostic regression checks.

These are not a physical-device or rendered-game test.
"""
from pathlib import Path
from math import floor, sqrt, atan, tan, radians, degrees

root=Path(__file__).resolve().parents[1]
s=(root/'ios-runtime-draft/gl.c').read_text()
begin=s.index('FIFO renderer: queue stock texture before draw')
drop=s.index('Upload commands own their copies',begin)
segment=s[begin:drop]
assert segment.index('upload_level(r, 0)') < segment.index('texmod_probe(r)') < segment.index('C_DRAW')
assert segment.count('C_DRAW')==2
assert s.index('res_drop_bits(r)',drop)>drop
assert 'if (!pthread_create(&w,NULL,watchdog,NULL))' in s
assert 'gl: missing texture fallback' in s and 'gl: slow texture upload' in s
assert 'int grade = ios_grade_enabled();' in s
# R6 onward stores the grade in the validated Settings path, not a legacy flag file.
assert 'options_get_color_grade()==1' in s
assert 'usm_visual_preset_current()!=USM_VISUAL_ORIGINAL' in s
p=(root/'ios-runtime-draft/android_platform.c').read_text()
assert 'USM_DIAG_LIMIT 262144u' in p and p.index('diagnostic_begin();')>p.index('mkdirs(g_save_dir);')
assert 'diagnostic-previous.txt' in p and 'diagnostic-stall-previous.txt' in p

def dims(w,h,scale):
    ar=w/h; hh=2*floor(min(1080,1920/ar,sqrt(600000/ar),h*scale)/2)
    ww=2*floor(ar*hh/2)
    return ww,hh
for w,h,scale in [(1536,709,1),(852,393,3),(844,390,3),(667,375,2),(736,414,3),(932,430,3),(1024,768,2),(1194,834,2)]:
    rw,rh=dims(w,h,scale)
    assert 160<=rw<=1920 and 90<=rh<=1080 and rw*rh<=600000
    assert abs(rw/rh/(w/h)-1)<.002
    print('viewport',w,h,'->',rw,rh,'pixels',rw*rh)
rw,rh=dims(1536,709,1)
assert rw*rh<1280*720*.66
h1=radians(60);v1=2*atan(tan(h1/2)/(4/3));h2=2*atan(tan(v1/2)*rw/rh)
assert abs(degrees(2*atan(tan(h2/2)/(rw/rh)))-degrees(v1))<1e-8

def mipbytes(w,h,bpp,mip):
    n=w*h*bpp
    while mip and (w>1 or h>1):
        w=max(1,w//2);h=max(1,h//2);n+=w*h*bpp
    return n
assert mipbytes(2048,2048,2,True)==11184810
assert mipbytes(2048,2048,4,True)==22369620
assert mipbytes(7,3,4,True)==100
assert mipbytes(1,8,2,True)==mipbytes(8,1,2,True)==30
assert mipbytes(8,8,4,False)==256 and mipbytes(1,1,4,True)==4
print('R5 source FIFO order, bounded diagnostics, 8 viewport sizes, Hor+ projection and texture-storage arithmetic PASS')
