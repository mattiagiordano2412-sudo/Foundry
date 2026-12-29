"""Compile/link actual GLES shaders and read back synthetic pixels; no game data."""
import ast,ctypes as C,os,re,sys
from pathlib import Path
os.environ.setdefault('EGL_PLATFORM','surfaceless')
os.environ.setdefault('LIBGL_ALWAYS_SOFTWARE','1')
E=C.CDLL('libEGL.so.1');G=C.CDLL('libGLESv2.so.2')
U=C.c_uint;I=C.c_int;P=C.c_void_p;F=C.c_float
def func(lib,name,restype,*args):
 f=getattr(lib,name);f.restype=restype;f.argtypes=args;return f
display=func(E,'eglGetDisplay',P,P)(None)
a,b=I(),I();assert func(E,'eglInitialize',U,P,C.POINTER(I),C.POINTER(I))(display,C.byref(a),C.byref(b))
assert func(E,'eglBindAPI',U,U)(0x30a0)
config=P();n=I();attrs=(I*13)(0x3033,1,0x3040,0x40,0x3024,8,0x3023,8,0x3022,8,0x3021,8,0x3038)
assert func(E,'eglChooseConfig',U,P,C.POINTER(I),C.POINTER(P),I,C.POINTER(I))(display,attrs,C.byref(config),1,C.byref(n)) and n.value
surface=func(E,'eglCreatePbufferSurface',P,P,P,C.POINTER(I))(display,config,(I*5)(0x3057,8,0x3056,8,0x3038))
ctx=func(E,'eglCreateContext',P,P,P,P,C.POINTER(I))(display,config,None,(I*3)(0x3098,3,0x3038))
assert surface and ctx and func(E,'eglMakeCurrent',U,P,P,P,P)(display,surface,surface,ctx)
source=Path(sys.argv[1]).read_text()
def shader_text(symbol):
 body=re.search(r'static const char\* '+symbol+r'\s*=\s*((?:"(?:\\.|[^"\\])*"\s*)+);',source).group(1)
 return ''.join(ast.literal_eval(s) for s in re.findall(r'"(?:\\.|[^"\\])*"',body)).encode()
create=func(G,'glCreateShader',U,U);src=func(G,'glShaderSource',None,U,I,C.POINTER(C.c_char_p),C.POINTER(I));comp=func(G,'glCompileShader',None,U)
def make_shader(name,kind):
 s=create(kind);code=shader_text(name);p=C.c_char_p(code);length=I(len(code));src(s,1,C.byref(p),C.byref(length));comp(s);ok=I();func(G,'glGetShaderiv',None,U,U,C.POINTER(I))(s,0x8b81,C.byref(ok))
 if not ok.value:
  log=C.create_string_buffer(8192);func(G,'glGetShaderInfoLog',None,U,I,C.POINTER(I),P)(s,len(log),None,log);raise RuntimeError(log.value)
 return s
def program(fs):
 p=func(G,'glCreateProgram',U)()
 for s in (make_shader('vs',0x8b31),make_shader(fs,0x8b30)):func(G,'glAttachShader',None,U,U)(p,s)
 func(G,'glLinkProgram',None,U)(p);ok=I();func(G,'glGetProgramiv',None,U,U,C.POINTER(I))(p,0x8b82,C.byref(ok));assert ok.value,fs
 print(fs,'compiled and linked in Mesa GLES3')
 return p
post=program('fs_post');fg=program('fs_framegen')
gl=lambda n,r,*a:func(G,n,r,*a)
vao=U();gl('glGenVertexArrays',None,I,C.POINTER(U))(1,C.byref(vao));gl('glBindVertexArray',None,U)(vao)
tex=U();gl('glGenTextures',None,I,C.POINTER(U))(1,C.byref(tex));gl('glActiveTexture',None,U)(0x84c0);gl('glBindTexture',None,U,U)(0xde1,tex)
col=(64,128,192,255);data=(C.c_ubyte*4)(*col)
gl('glTexImage2D',None,U,I,I,I,I,I,U,U,P)(0xde1,0,0x8058,1,1,0,0x1908,0x1401,data)
for k in (0x2800,0x2801):gl('glTexParameteri',None,U,U,I)(0xde1,k,0x2600)
gl('glViewport',None,I,I,I,I)(0,0,8,8)
gl('glUseProgram',None,U)(post)
loc=gl('glGetUniformLocation',I,U,C.c_char_p)
def ui(name,value):gl('glUniform1i',None,I,I)(loc(post,name.encode()),value)
for name in ('u_tex','u_fxaa_level','u_sharpen_mode'):ui(name,0)
gl('glUniform2f',None,I,F,F)(loc(post,b'u_inv_res'),.125,.125)
def draw(on):
 ui('u_color_grade',on);gl('glDrawArrays',None,U,I,I)(4,0,3)
 out=(C.c_ubyte*4)();gl('glReadPixels',None,I,I,I,I,U,U,P)(4,4,1,1,0x1908,0x1401,out);return tuple(out)
off=draw(0);on=draw(1);assert all(abs(a-b)<=1 for a,b in zip(off,col)),(off,col)
x=[v/255 for v in col[:3]];t=[.88*v+.12*v*v*(3-2*v) for v in x];l=sum(v*k for v,k in zip(t,(.2126,.7152,.0722)));expected=tuple(round(max(0,min(1,l+(v-l)*1.05))*255) for v in t)+(255,)
assert all(abs(a-b)<=2 for a,b in zip(on,expected)),(on,expected)
assert off!=on
print('Color grade OFF:',off,'ON:',on,'expected:',expected)
print('Verified real GLES shader execution on synthetic data; not iPhone performance.')
