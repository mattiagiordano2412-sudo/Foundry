return {abi=1,camera=function(rx,ry,ix,iy,g)
 local x=-rx*(ix==1 and -1 or 1)*g/1000
 local y=-ry*3*(iy==1 and -1 or 1)*g/1000
 local function trunc(v) if v<0 then return math.ceil(v) else return math.floor(v) end end
 return math.max(-32768,math.min(32767,trunc(x))),math.max(-16384,math.min(16384,trunc(y)))
end}
