extends RefCounted
## Low-resolution projected bounce for already authored lamps. Actual close
## illumination still comes from the existing small moving OmniLight pool.

const SIZE := 1024
const BOUNDS := Rect2(-2048,-1792,4096,3584)
const RADIUS := 13.5

static func build(terrain: Node3D) -> ImageTexture:
	var pixels := PackedByteArray()
	pixels.resize(SIZE*SIZE*2)
	var step := BOUNDS.size/float(SIZE)
	for lamp in terrain.day_night_lamp_points:
		var point := Vector2(lamp.x,lamp.z)
		var base: float = terrain.ground(point)
		var low := Vector2i(((point-BOUNDS.position-Vector2.ONE*RADIUS)/step).floor())
		var high := Vector2i(((point-BOUNDS.position+Vector2.ONE*RADIUS)/step).ceil())
		var ground_byte := roundi(clampf((base+4.0)/128.0,0.0,1.0)*255.0)
		for y in range(maxi(0,low.y),mini(SIZE,high.y)):
			for x in range(maxi(0,low.x),mini(SIZE,high.x)):
				var cell := BOUNDS.position+(Vector2(x,y)+Vector2.ONE*.5)*step
				var distance := point.distance_to(cell)
				var strength := roundi((1.0-smoothstep(1.3,RADIUS,distance))*215.0)
				var index := (y*SIZE+x)*2
				if strength<=pixels[index]:
					continue
				pixels[index] = strength
				pixels[index+1] = ground_byte
	var image := Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RG8,pixels)
	return ImageTexture.create_from_image(image)
