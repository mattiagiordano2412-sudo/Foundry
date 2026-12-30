-- Different gameplay operation, not a setting: nonlinear response w/ small deadzone.
return {abi=1,camera=function(rx,ry,ix,iy,g)
 local function curve(v,axis) local sign=v<0 and -1 or 1;local a=math.abs(v);if a<420 then return 0 end;local f=(a-420)/32348;return sign*math.floor((0.55*f+0.45*f*f)*axis*g/1000) end
 local x=curve(-rx,32767)*(ix==1 and -1 or 1)
 local y=curve(-ry,24000)*(iy==1 and -1 or 1)
 return math.max(-32768,math.min(32767,x)),math.max(-16384,math.min(16384,y))
end, context=function(action,live,baseline,prompt) if prompt==1 then return 1 end;if action==2 and live==1 then return 0 end;return baseline end}
