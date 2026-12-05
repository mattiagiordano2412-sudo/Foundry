#ifndef FOUNDRY_FINISH_LIBRARY
#define FOUNDRY_FINISH_LIBRARY

uniform sampler2D finish_library : repeat_disable, filter_linear_mipmap_anisotropic;

// Each square has 16 pixels of periodic padding. Take gradients in the
// unwrapped coordinates so duplicate tile boundaries don't pick a blurred mip.
vec4 foundry_finish(vec2 uv, int family) {
	vec2 origin=vec2(float(family%2),float(family/2))*.5;
	return textureGrad(finish_library,origin+vec2(.03125)+fract(uv)*.4375,dFdx(uv)*.4375,dFdy(uv)*.4375);
}

vec3 foundry_relief_normal(vec3 n,vec3 p,vec2 uv,vec2 remapped) {
	vec3 dp1=dFdx(p);
	vec3 dp2=dFdy(p);
	vec2 du1=dFdx(uv);
	vec2 du2=dFdy(uv);
	vec3 q2=cross(dp2,n);
	vec3 q1=cross(n,dp1);
	vec3 t=q2*du1.x+q1*du2.x;
	vec3 b=q2*du1.y+q1*du2.y;
	float m=inversesqrt(max(max(dot(t,t),dot(b,b)),0.0000000001));
	return normalize(n+(t*remapped.x+b*remapped.y)*m);
}
#endif
