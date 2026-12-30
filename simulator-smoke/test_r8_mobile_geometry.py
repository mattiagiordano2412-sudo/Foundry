#!/usr/bin/env python3
"""Geometry fixtures from the owner phone's actual normalized landscape layout.
These verify math only, not the guest render hook or hardware behavior."""
import math, pathlib, importlib.util
p=pathlib.Path(__file__).parent
checks=0
def check(ok):
 global checks
 assert ok
 checks+=1
def tiles(l,r,hx,side):
 inner=r if side else l
 outer=320+((640 if side else 0)-320)/hx
 strip=(r-l)*.18
 out=[]
 for n in range(16):
  remain=outer-inner if side else inner-outer
  if remain<=.05:break
  d=min(remain,strip);nxt=inner+(d if side else -d)
  a=.18 if n%2 else 0;e=a+(-1 if n%2 else 1)*d/(r-l)
  if side:a,e=1-a,1-e
  out.append((inner,nxt,a,e));inner=nxt
 return outer,inner,out
for w,h in [(1536,709),(2048,945),(1280,720),(2340,1080),(2796,1290),(1024,768),(1920,1080)]:
 hx=min(1.,(4/3)/(w/h))
 if hx<.999:
  # Source edge strip remains entirely outside logo zone (~22-78% in screenshot).
  for side in (False,True):
   outer,inner,t=tiles(0,640,hx,side)
   check(abs(outer-inner)<.051)
   for i,(start,end,a,e) in enumerate(t):
    check(max(a,e)<=.18+1e-8 if not side else min(a,e)>=.82-1e-8)
    check(abs(abs(end-start)/(640)-abs(e-a))<1e-8)
    if i:check(abs(t[i-1][1]-start)<1e-8 and abs(t[i-1][3]-a)<1e-8)
  # Original central composite isn't stretched or cropped.
  check(abs((640*hx)*(w/640)-h*4/3)<1e-6)
 # Original miniature geometry measured from owner screenshot, approx raw width 394, height 97.
 for bw,bh in [(394,97),(350,64),(430,120),(280,50)]:
  f=min(1.32,276/(bw*hx),104/bh)
  if f<.65:continue
  left=320-bw*f*hx*.5;right=320+bw*f*hx*.5;top=440-bh*f
  check(left>=182-1e-8 and right<=458+1e-8)
  check(top>=336-1e-8 and 440<480)
  check(abs(left+right-640)<1e-8)
  edge=(left-25)*w/640
  check(edge>0)
  # UI points, use width in points from geometrical equivalent screenshot.
  sw=w/2;sh=h/2;rad=min(52,max(36,sh*.14));safeLeft=min(30,sw*.035)
  edge2=edge/2
  for x in (safeLeft+rad,sw*.25,sw*.49):
   anchor=max(safeLeft+rad+2,min(x,edge2-rad-8))
   # If extremely narrow, fixed minimum prevents ring outside safe area; don't pretend
   # the hint has room for arbitrary mobile touch. Actual phone layouts satisfy both.
   if edge2>=safeLeft+2*rad+10:check(anchor+rad<=edge2-8+1e-8)
   check(anchor-rad>=safeLeft+2-1e-8)
# Verify the actual integrated generated runtime, not a separately edited snapshot.
out=p.parent
s=(out/'ios-runtime-draft/hud_fix.c').read_text()
for evidence in ['"loading_bkg"','"mm_loading_bar_gauge"','0x60c37bu','0x60d435u','tb_small_gradient_hints','cx+extent<-2.f','mm_bkg_']:
 check(evidence in s)
check('r8_loading_extend(c,&h,q,left,right,top,bottom)' in s)
check('r8_loading_backdrop_mark()' in s)
u=(out/'port-input/USMTouchView.m').read_text()
check('if(loadingUI||(modalUI&&contextMode!=USM_TOUCH_NATIVE_MENU))return;' in u)
# R11 permits three specific native affordances (map, profile Back and pause
# Resume) to render without bringing back the world control grid.
check('if(usm_ui_suppress(loadingUI,modalUI,startUI,contextMode==USM_TOUCH_NATIVE_MENU,directUI,toolsOpen))' in u)
check('if(menuShown||(!mapUI&&!profileBackUI&&!pauseResumeUI&&usm_ui_suppress(loadingUI,modalUI,startUI' in u)
check('if(mapUI&&!CGRectIsEmpty(b))' in u)
check('if(profileBackUI&&!CGRectIsEmpty(b))' in u)
check('if(pauseResumeUI&&!CGRectIsEmpty(b))' in u)
check('usm_mini_hint_active()' in u)
fps=(out/'ios-runtime-draft/fps60.c').read_text();check('if(normal_world_render)usm_loading_frame_end(loading_epoch)' in fps)
print(f'{checks} geometry/source assertions passed; runtime render and phone QA remain required')
