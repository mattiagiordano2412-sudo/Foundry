return {abi=1,camera=function(x,y,ix,iy,g)
 local ax,ay=-x*g/1000,-3*y*g/1000
 if ix==1 then ax=-ax end;if iy==1 then ay=-ay end
 return math.floor(math.max(-32768,math.min(32767,ax))),math.floor(math.max(-16384,math.min(16384,ay)))
end,movement=function(x,y,fx,fy)
 -- Smooth low-input acceleration based on actual radial deflection.
 local r=math.sqrt(x*x+y*y);if r<1800 then return 0,0 end
 local normalized=math.min(1,(r-1800)/(32767-1800));local curve=normalized*(0.6+0.4*normalized)
 return math.floor(x/r*curve*32766),math.floor(y/r*curve*32766)
end,context=function(action,live,baseline,forced)
 if forced==1 then return baseline end
 -- Programmatically reveal punch and kick when positive airborne+combat both occur.
 if live&1~=0 and live&4~=0 and (action==2 or action==3) then return 1 end
 return baseline
end,crowd=function(native,cap,pool,extra)
 if extra==0 and pool==12 then return math.floor(math.min(native,cap)*0.92) end
 return math.min(native,cap)
end}
