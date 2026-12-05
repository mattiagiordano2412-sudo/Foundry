extends "res://scripts/graphics/district_atelier.gd"
## Four individually styled blocks instead of repeating generic streets.
## Here x is lateral and z=-distance along the existing imported Hood street.
static func attach(to: Node3D,small: bool) -> void:
	var work := new()
	to.add_child(work)
	work.begin("Hood_District_Atelier",small)
	work.create()
	work.finish()

func create() -> void:
	shop(7.15,-16.74,-1,"ALIMENTARI", "ORTO DEL GIORNO",Color("#32786e"),Color("#e4bf7f"),0)
	shop(7.15,-28.31,-1,"FORNO 24","PANE CALDO  /  CAFFE",Color("#77546c"),Color("#e4bf7f"),1)
	shop(7.17,-43.72,-1,"LAVANDERIA","LAVAGGIO  /  ASCIUGATURA",Color("#437888"),Color("#b7d0cf"),2)
	shop(7.22,-77.09,-1,"OFFICINA BICI","RITIRO  /  RICAMBI",Color("#a46a45"),Color("#efc98b"),3)
	shop(-7.02,-46.94,1,"CIRCOLO DEL PONTE","MUSICA  /  VICINATO",Color("#664f67"),Color("#e1c0ac"),4)
	court_edge()
	club_garden()
	public_square()
	service_blocks()
	residential_fronts()
	backs_and_alleys()
	build_a_distinct_skyline()
	dress_pavements()
	authored["Hood"]=5

func local_basis(side: int) -> Basis:
	return Basis(Vector3.UP,PI*.5*float(side))

func shop(x: float,z: float,side: int,title: String,subheading: String,palette: Color,accent: Color,theme: int) -> void:
	var frame := Transform3D(local_basis(side),Vector3(x,0,z))
	var yaw := PI*.5*float(side)
	var ground_tone := palette.darkened(.05)
	# Deeper architectural detail without altering the existing shell, doorway,
	# fire escapes or shop glass.
	box(frame*Vector3(0,3.98,.12),Vector3(7.62,.28,.26),ground_tone,yaw)
	box(frame*Vector3(0,4.14,.12),Vector3(7.72,.085,.38),STONE,yaw)
	for x2 in [-3.35,3.35]:
		box(frame*Vector3(x2,3.78,.52),Vector3(.34,.32,.96),palette,yaw)
		box(frame*Vector3(x2,2.14,.29),Vector3(.22,2.6,.24),ground_tone,yaw)
		box(frame*Vector3(x2,.33,.32),Vector3(.28,.28,.34),STONE,yaw)
	# Arched tile frieze, bands under upper windows and a second hanging sign.
	for i in 12:
		var t := -2.94+float(i)*.53
		box(frame*Vector3(t,3.96,.28),Vector3(.44,.082,.041),accent if i%3==0 else CREAM.darkened(.1),yaw,false)
	var bracket := -3.13 if theme%2==0 else 3.17
	for lift in [3.01,3.52]:
		box(frame*Vector3(bracket,lift,.63),Vector3(.085,.075,.78),DARK,yaw)
	box(frame*Vector3(bracket,3.27,.99),Vector3(.065,.61,.96),palette,yaw)
	box(frame*Vector3(bracket,3.55,.99),Vector3(.081,.075,1.04),accent,yaw)
	box(frame*Vector3(bracket,2.97,.99),Vector3(.081,.064,1.04),accent,yaw)
	label(title,frame*Vector3(bracket+.04,3.27,.98),.114,yaw+PI*.5,WHITE)
	label(title,frame*Vector3(bracket-.04,3.27,.98),.114,yaw-PI*.5,WHITE)
	label(subheading,frame*Vector3(0,3.959,.318),.15,yaw,WHITE)
	# Different display tables/containers well outside the main door.
	for x2 in [-2.64,2.64]:
		plate("Hood shop tiles",frame*Vector3(x2,.137,.61),Vector2(1.48,.76),palette.darkened(.15),yaw,.003)
		for edge in [-.31,.31]:
			plate("Hood shop tiles",frame*Vector3(x2,.147,.61+edge),Vector2(1.42,.032),accent,yaw)
	if theme in [0,1]:
		var desk := -2.78 if theme==0 else 2.76
		box(frame*Vector3(desk,.53,.67),Vector3(1.25,1.03,.60),WOOD.darkened(.14),yaw)
		box(frame*Vector3(desk,1.07,.67),Vector3(1.34,.091,.67),CREAM,yaw)
		for i in 3:
			var xx := desk-.35+.35*i
			box(frame*Vector3(xx,1.12,.64),Vector3(.32,.058,.49),WOOD,yaw,false)
			for j in 3:
				var p := frame*Vector3(xx-.10+.10*j,1.19,.61+float(j%2)*.12)
				barrel(p,Vector3(.079,.111,.087),[Color("#bd572c"),Color("#ba934a"),Color("#708649")][(i+j+theme)%3],false)
	if theme==2:
		for i in 3:
			var xx := -2.83+float(i)*.42
			box(frame*Vector3(xx,.69,.38),Vector3(.38,1.14,.28),palette.lightened(.11),yaw,false)
			box(frame*Vector3(xx,.78,.535),Vector3(.27,.29,.043),GLASS,yaw,false)
		label("PRESSING   07–21",frame*Vector3(2.4,1.30,.26),.17,yaw,WHITE)
	if theme==3:
		for i in 3:
			var xs := -3.03+i*.44
			barrel(frame*Vector3(xs,.28+.06*i,.56),Vector3(.36+.05*i,.24+.07*i,.36+.05*i),DARK)
			box(frame*Vector3(xs,.45,.36),Vector3(.045,.76,.045),METAL,yaw)
		prop("retail_crate",frame*Vector3(2.61,.14,.60),Vector3(.53,.44,.49),yaw)
		prop("parcel",frame*Vector3(3.13,.14,.54),Vector3(.34,.31,.41),yaw+.08)
	if theme==4:
		for a in [-2.1,2.15]:
			box(frame*Vector3(a,1.65,.18),Vector3(1.8,1.15,.095),palette,yaw)
			box(frame*Vector3(a,1.12,.27),Vector3(1.94,.075,.21),accent,yaw)
			label("CIRCOLO",frame*Vector3(a,1.66,.25),.21,yaw,WHITE)

func court_edge() -> void:
	# Leave the regulation playing paint and the backboards alone. Add a
	# perimeter identity, sponsor wall, spectator area and equipment cage.
	var court_colors := [Color("#486773"),Color("#49635f"),Color("#557279"),Color("#b18558")]
	for i in 18:
		var z := -11.9-float(i)*1.24
		plate("Court border",Vector3(-21.82,.094,z),Vector2(.44,1.16),court_colors[i%court_colors.size()],0)
		if i%4==0:
			plate("Court border accents",Vector3(-22.08,.099,z),Vector2(.06,.68),CREAM)
	for i in 8:
		var x := -20.6+float(i)*1.15
		box(Vector3(x,2.12,-34.10),Vector3(1.09,.89,.091),court_colors[(i+2)%4],0,false)
		box(Vector3(x,1.64,-34.10),Vector3(1.08,.076,.124),STONE,0,false)
		box(Vector3(x,2.63,-34.10),Vector3(1.08,.067,.124),CREAM,0,false)
	box(Vector3(-16.5,2.23,-34.04),Vector3(5.52,.46,.070),DARK)
	label("HOOD COURT",Vector3(-16.5,2.23,-33.988),.31,0,WHITE)
	prop("street_seat",Vector3(-22.9,.05,-23.4),Vector3(.57,1.02,1.9),PI*.5,true)
	prop("recycle_bin",Vector3(-22.72,.05,-26.44),Vector3(.52,.77,.50),.15)
	prop("garden_bush",Vector3(-23.90,.03,-26.7),Vector3(1.17,.65,1.03),.17)
	new_traversable.append([Vector3(-14.97,.15,-21.5),Vector3(-14.97,.15,-27.5)])

func club_garden() -> void:
	var origin := Vector3(-14.56,.024,-80.30)
	var teal := Color("#4b7465")
	# Framed plaza, multiple plants in broken linear beds and a raised
	# neighborhood noticeboard. The middle remains open from gate to fountain.
	for side in [-1,1]:
		for i in 8:
			var x := (5.16 if side>0 else -6.03)+.18*float(i%2)
			var z := -6.3+float(i)*1.73
			plate("Garden ceramic",origin+Vector3(x,.033,z),Vector2(.68,1.62),Color("#817a65").lerp(CREAM,float(i%3)*.10))
			var shrub: String = ["flowering_low","evergreen_hedge","flowering_hedge","hedge_broad"][i%4]
			prop(shrub,origin+Vector3(x+.55*side,.03,z+.31),Vector3(1.01,.57+.083*(i%3),1.25),float(i)*.98)
	for i in 9:
		var stripe := origin+Vector3(-4.84+.99*i,.03,6.52)
		plate("Garden mosaic",stripe,Vector2(.91,.42),Color("#67918c") if i%2 else Color("#bc947a"))
	plate("Garden route",origin+Vector3(.20,.029,0),Vector2(1.74,9.78),Color("#ad9682"))
	for x in [-1.25,1.25]:
		box(origin+Vector3(x,.86,-5.95),Vector3(.121,1.73,.125),DARK)
	box(origin+Vector3(0,1.51,-5.95),Vector3(2.68,.74,.15),teal)
	box(origin+Vector3(0,1.90,-5.95),Vector3(2.88,.085,.22),CREAM)
	label("GIARDINO DEL PIOPPO",origin+Vector3(0,1.52,-5.852),.19,0,WHITE)
	prop("street_seat",origin+Vector3(4.0,.07,5.30),Vector3(1.89,1.04,.61),PI*.96)
	prop("sorting_bin",origin+Vector3(3.09,.058,5.81),Vector3(.46,.79,.53),.08)
	new_traversable.append([Vector3(-16.2,.15,-80.3),Vector3(-11.98,.15,-80.3)])

func public_square() -> void:
	# A formerly empty side strip becomes a genuinely usable pocket square.
	# Its entrance shares the unobstructed existing footpath at x=-19.1.
	var center := Vector3(-23.17,0,-100.67)
	var steel := Color("#40545b")
	var salmon := Color("#bd765e")
	var teal := Color("#577c6e")
	for row in 11:
		for col in 6:
			var u := -2.37+.82*float(col)
			var v := -4.31+.85*float(row)
			var hue: Color = [Color("#ac9c83"),Color("#bdac90"),Color("#a2927a"),Color("#c1ab91")][(row*5+col*13)%4]
			plate("Hood civic tiles",center+Vector3(u,.075,v),Vector2(.796,.826),hue)
			if col==0:
				plate("Hood civic border",center+Vector3(u-.451,.085,v),Vector2(.058,.793),teal)
	for lane in 6:
		plate("Hood plaza entrance",Vector3(-19.40-.44*lane,.083,-99.28),Vector2(.425,2.38),Color("#8c9a83"))
		plate("Hood plaza guide",Vector3(-19.40-.44*lane,.091,-100.46),Vector2(.36,.078),CREAM)
	# Two light roof structures separated by the main walk line.
	for block in [-1,1]:
		var z := float(block)*3.25
		for x in [-1.76,1.58]:
			for d in [-.84,.85]:
				var pin := center+Vector3(x,1.451,z+d)
				box(pin,Vector3(.158,2.83,.16),steel)
				box(pin-Vector3.UP*1.28,Vector3(.22,.29,.22),salmon)
				solid(pin,Vector3(.16,2.83,.16))
		for j in 9:
			var x := -1.78+float(j)*.42
			box(center+Vector3(x,2.86,z),Vector3(.405,.11,2.24),salmon if (j+block)%3==0 else CREAM)
		box(center+Vector3(0,2.79,z+.96),Vector3(3.77,.17,.14),steel)
		box(center+Vector3(0,2.79,z-.96),Vector3(3.77,.17,.14),steel)
		for j in 2:
			var base := center+Vector3(-1.04+j*1.31,0,z)
			barrel(base+Vector3.UP*.431,Vector3(.14,.81,.15),steel)
			barrel(base+Vector3.UP*.845,Vector3(.84,.079,.81),CREAM)
			prop("street_seat",base+Vector3(0,.086,.67),Vector3(1.05,.79,.43),PI)
		box(center+Vector3(0,2.75,z+.99),Vector3(1.67,.24,.13),teal)
		label("PIAZZETTA 17" if block==-1 else "BAR DEL PONTE",center+Vector3(0,2.75,z+1.068),.134,0,WHITE)
	# Facing the alley, a chalkboard and neighborhood poster board announce
	# the turn from the street. Center passage deliberately left free.
	for side in [-1,1]:
		var k := center+Vector3(-.72,.0,1.25*side)
		box(k+Vector3.UP*1.31,Vector3(.10,2.57,.108),WOOD)
		box(k+Vector3(0,1.95,0),Vector3(.101,.56,.47),salmon)
		barrel(k+Vector3(.05,2.25,0),Vector3(.53,.096,.52),CREAM)
	var notice := center+Vector3(-1.99,0,0)
	box(notice+Vector3.UP*1.09,Vector3(.115,2.16,.183),DARK)
	box(notice+Vector3.UP*1.64,Vector3(.121,.92,1.36),teal)
	box(notice+Vector3.UP*2.15,Vector3(.23,.081,1.47),CREAM)
	label("PIAZZETTA 17",notice+Vector3(.067,1.80,0),.145,PI*.5,WHITE)
	label("MERCATO  /  INCONTRI",notice+Vector3(.067,1.46,0),.095,PI*.5,WHITE)
	for i in 4:
		var p := center+Vector3(-1.90,.095,-2.14+i*1.45)
		box(p+Vector3.UP*.16,Vector3(.57,.33,.72),teal)
		prop(["flowering_hedge","flowers_wild","garden_bush","flowering_low"][i],p+Vector3.UP*.325,Vector3(.51,.43,.59),i*.91)
	prop("recycle_bin",center+Vector3(1.78,.09,-2.25),Vector3(.54,.65,.51),.31)
	new_traversable.append([Vector3(-18.78,.22,-99.28),Vector3(-23.85,.22,-99.28)])
	authored["Piazzetta 17"]=1
	# Keep people across the interior social strip, not at the single
	# entrance. Residents can gather without trapping a returning player.
	people_route(24,"Piazzetta 17",Vector3(-19.45,0,-101.35),Vector3(-25.77,0,-101.34),.55,[1,2],[6,17,18,19],3)

func residential_fronts() -> void:
	# The original blocks and door/collision coordinates stay intact. These
	# four narrow entry assemblies are built back from the clear sidewalk.
	var addresses := [
		[7.18,-53.43,-1,"19",Color("#925d57"),Color("#cba88a")],
		[-7.205,-56.93,1,"22",Color("#627c67"),Color("#c6be97")],
		[-7.47,-97.90,1,"31",Color("#6a768b"),Color("#ded0aa")],
		[7.065,-98.33,-1,"36",Color("#9a6850"),Color("#daba8c")],
	]
	for i in addresses.size():
		var a: Array = addresses[i]
		var side := int(a[2])
		var yaw := float(side)*PI*.5
		var frame := Transform3D(local_basis(side),Vector3(a[0],0.0,a[1]))
		var base: Color = a[4]
		var trim: Color = a[5]
		var threshold := frame*Vector3(0,.134,.31)
		plate("Hood residential thresholds",threshold,Vector2(1.43,.66),base.lightened(.20),yaw)
		for tile in 6:
			var x := -.61+float(tile)*.243
			plate("Hood threshold mosaic",frame*Vector3(x,.142,.583),Vector2(.192,.091),trim if (i+tile)%2==0 else base,yaw)
		for x in [-.81,.81]:
			box(frame*Vector3(x,1.37,.074),Vector3(.14,2.50,.24),trim,yaw)
			box(frame*Vector3(x,.32,.11),Vector3(.21,.41,.30),base.darkened(.21),yaw)
			box(frame*Vector3(x,2.46,.18),Vector3(.17,.18,.37),base,yaw)
		var upper := frame*Vector3(0,2.59,.18)
		box(upper,Vector3(1.89,.34,.36),base,yaw)
		box(upper+Vector3.UP*.172,Vector3(1.96,.07,.45),trim,yaw)
		box(frame*Vector3(.53,2.56,.374),Vector3(.25,.22,.036),DARK,yaw)
		label(a[3],frame*Vector3(.53,2.56,.402),.125,yaw,WHITE)
		var fixture := frame*Vector3(-.72,2.25,.285)
		box(fixture,Vector3(.13,.21,.17),DARK,yaw)
		box(frame*Vector3(-.72,2.24,.381),Vector3(.082,.116,.087),Color("#e2cd8f"),yaw,false)
		if i in [0,2]:
			for j in 6:
				var x := -.80+.32*float(j)
				box(frame*Vector3(x,2.88,.315),Vector3(.312,.115,.652),base if j%2==0 else trim,yaw)
			for ox in [-.80,.80]:
				rail(frame*Vector3(ox,2.49,.18),frame*Vector3(ox,2.84,.59),.075,DARK)
		else:
			var split := .88 if i==1 else 1.07
			var start := frame*Vector3(-split,2.72,.05)
			var tip := frame*Vector3(0,2.97,.46)
			rail(start,tip,.11,trim)
			rail(tip,frame*Vector3(split,2.72,.05),.11,trim)
			box(frame*Vector3(0,2.71,.21),Vector3(split*2.15,.095,.46),base,yaw)
		# Alternate planters and brick mailbox recesses between entrances.
		for u in [-1,1]:
			var x := float(u)*(1.31 if i%2==0 else 1.51)
			if (u+i)%2==0:
				box(frame*Vector3(x,.258,.225),Vector3(.52,.28,.39),base,yaw)
				prop("flowering_low",frame*Vector3(x,.407,.226),Vector3(.47,.37,.354),yaw+.18)
			else:
				box(frame*Vector3(x,1.28,.116),Vector3(.33,.31,.24),base.darkened(.21),yaw)
				box(frame*Vector3(x,1.34,.264),Vector3(.205,.042,.034),DARK,yaw,false)
		var street_offset := .91 if i==3 else 1.22
		new_traversable.append([frame*Vector3(-2.10,.23,street_offset),frame*Vector3(2.10,.23,street_offset)])
	authored["Residential entrances"]=addresses.size()

func service_blocks() -> void:
	for i in 4:
		var x := 27.4+float(i%2)*5.5
		var z := -67.7-float(i)*12.7
		var h := 5.2+float(i%3)*1.38
		prop(["block_d","block_h","block_f","block_b"][i],Vector3(x,.0,z),Vector3(6.6,h,8.5),PI*.5,true,161.0)
	# Secondary skyline on the back of the block, behind the existing boundary.
	prop("tall_tank",Vector3(24.2,.0,-110.9),Vector3(3.45,8.3,3.6),.61,true,180.0)
	for i in 3:
		var z := -83.8-float(i)*1.28
		prop(["workshop_skip","parcel","sorting_bin"][i],Vector3(23.34,.047,z),Vector3(.85,.89,.67),PI+.10*float(i),true)
	for i in 4:
		box(Vector3(21.54,.06,-82.18-float(i)*1.91),Vector3(2.10,.034,.051),STRIPE,PI*.5,false)
	box(Vector3(22.40,2.39,-89.55),Vector3(2.46,.53,.14),RUST)
	label("CORTILE BICI",Vector3(22.40,2.40,-89.454),.18,0,WHITE)

func backs_and_alleys() -> void:
	# A second visual route behind the retail street, independent of the front
	# shop signs: loading bays, repaired paving, roll-up doors, reused shutters.
	var wall_sets := [
		[Vector3(21.54,0,-12.8),"FORNO 24  /  CONSEGNE",Color("#98715e")],
		[Vector3(21.54,0,-29.8),"BOTTEGHE  /  MAGAZZINO",Color("#5e7a70")],
		[Vector3(21.54,0,-44.9),"LAVANDERIA  /  UFFICIO",Color("#5c7781")],
		[Vector3(21.54,0,-54.7),"RIPARAZIONI  /  SERVIZI",Color("#846772")],
	]
	for i in wall_sets.size():
		var marker: Vector3 = wall_sets[i][0]
		var finish_color: Color = wall_sets[i][2]
		var t := Transform3D(Basis(Vector3.UP,-PI*.5),marker)
		for j in 9:
			var u := -2.40+float(j)*.60
			plate("Alley drainage grid",t*Vector3(u,.048,.12),Vector2(.56,.24),finish_color.darkened(.25),-PI*.5)
			if j%2==0:
				plate("Alley paving edge",t*Vector3(u,.051,-.74),Vector2(.48,.044),CREAM,-PI*.5)
		box(t*Vector3(0,2.52,-.72),Vector3(4.78,.41,.19),finish_color,-PI*.5)
		box(t*Vector3(0,2.76,-.70),Vector3(5.04,.077,.32),CREAM,-PI*.5)
		label(wall_sets[i][1],t*Vector3(0,2.515,-.614),.143,-PI*.5,WHITE)
		for v in [-1,1]:
			box(t*Vector3(float(v)*1.65,2.89,-.58),Vector3(.09,.105,.63),DARK,-PI*.5)
			box(t*Vector3(float(v)*1.65,2.99,-.35),Vector3(.13,.12,.152),CREAM,-PI*.5)
		for j in 5:
			var l := j*.29+.29
			box(t*Vector3(0,l,-.78),Vector3(3.21,.19,.076),finish_color.darkened(.24+j*.05),-PI*.5,false)
		prop("retail_crate",t*Vector3(-1.25,.04,-.04),Vector3(.58,.47,.52),-PI*.5+i*.20)
		prop("parcel",t*Vector3(-1.32,.08,.51),Vector3(.42,.36,.38),-PI*.5)
		prop("road_hydrant" if i%2 else "recycle_bin",t*Vector3(2.56,.04,-.42),Vector3(.33,.56,.39),-PI*.5)
	authored["Rear service alley"]=4

func build_a_distinct_skyline() -> void:
	# Use the actual shells from build_hood.py. Roof masses sit within their
	# footprints, and outside facade accents don't intrude into the walk.
	var masonry := Color("#98755f")
	var slate := Color("#4c565f")
	var ivory := Color("#cab295")
	var palette := Color("#643f31")
	# The bakery was the same flat slab as the laundry. Its pitched loft and
	# brick chimneys now read at arrival and from across the court.
	var bakery := Vector3(11.47,8.95,-28.31)
	pitched_roof("Bakery loft",bakery,6.42,8.10,1.82,palette,ivory,true)
	for z in [-2.26,1.76]:
		var stem:=bakery+Vector3(.91,1.76,z)
		box(stem,Vector3(.75,1.17,.71),masonry)
		box(stem+Vector3.UP*.58,Vector3(.85,.16,.82),slate)
		box(stem+Vector3.UP*.665,Vector3(.57,.049,.52),DARK)
	# The laundry has a stepped mechanical penthouse, daylight strip and
	# condensation vents, not decorative residential trims.
	var laundry:=Vector3(11.72,7.43,-43.72)
	box(laundry+Vector3(1.47,.60,.27),Vector3(4.05,1.19,5.25),Color("#678281"))
	box(laundry+Vector3(1.47,1.246,.27),Vector3(4.17,.14,5.36),Color("#adaba0"))
	for z in [-1.22,.93,2.13]:
		box(laundry+Vector3(-.571,.64,z),Vector3(.069,.43,.65),GLASS,0,false)
		box(laundry+Vector3(-.610,.386,z),Vector3(.085,.070,.69),STONE,0,false)
	barrel(laundry+Vector3(2.16,1.99,1.12),Vector3(1.19,1.36,1.18),Color("#607771"))
	barrel(laundry+Vector3(2.16,2.70,1.12),Vector3(1.31,.10,1.31),DARK)
	# Coral flats get a recessed extra storey with a masonry stair tower.
	var flats:=Vector3(11.89,9.92,-53.43)
	box(flats+Vector3(.13,.96,2.07),Vector3(5.72,1.90,4.52),Color("#b5826a"))
	box(flats+Vector3(.13,1.96,2.07),Vector3(5.94,.18,4.71),ivory)
	for x in [-2.12,1.10]:
		box(flats+Vector3(x,.96,-.214),Vector3(.87,.86,.084),GLASS,0,false)
		box(flats+Vector3(x,.51,-.265),Vector3(.94,.08,.23),ivory,0,false)
	box(flats+Vector3(2.87,.91,-2.62),Vector3(1.47,1.82,1.82),masonry)
	box(flats+Vector3(2.87,1.91,-2.62),Vector3(1.55,.19,1.94),slate)
	# The social club is recognizable by its shallow raised dance-hall roof,
	# its high windows, pavilion colors and square marquee.
	var club:=Vector3(-11.84,7.28,-46.94)
	pitched_roof("Club raised hall",club+Vector3(.05,.0,1.63),6.88,8.3,1.0,Color("#4d6574"),Color("#bc9a79"),false)
	for z in [-2.52,-.72,1.04,2.8]:
		box(club+Vector3(3.55,.37,z+1.63),Vector3(.082,.44,1.19),Color("#69868a"),0,false)
		box(club+Vector3(3.62,.12,z+1.63),Vector3(.133,.052,1.23),ivory,0,false)
	# Bike repair at the far end gets a north-light workshop profile.
	var bikes:=Vector3(11.3,6.61,-77.09)
	for k in 2:
		var pole:=bikes+Vector3(float(k)*2.71-1.6,.02,.08)
		pitched_roof("Cycle shop skylight",pole,2.82,7.05,1.13,Color("#625b4b"),ivory,true)
		box(pole+Vector3(-1.26,.43,.0),Vector3(.156,.43,5.82),Color("#68868b"),0,false)
	authored["Hood working rooflines"]=5

func pitched_roof(title: String,o: Vector3,w: float,span: float,rise: float,skin: Color,gable: Color,slate_lines: bool) -> void:
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a:=o+Vector3(-w*.5,0,-span*.5)
	var b:=o+Vector3(w*.5,0,-span*.5)
	var c:=o+Vector3(-w*.5,0,span*.5)
	var d:=o+Vector3(w*.5,0,span*.5)
	var high_left:=o+Vector3(0,rise,-span*.5)
	var high_right:=o+Vector3(0,rise,span*.5)
	for part in [[a,c,high_right,skin.lightened(.082)],[a,high_right,high_left,skin.lightened(.082)],
			[b,high_right,d,skin],[b,high_left,high_right,skin],
			[a,b,high_left,gable],[c,high_right,d,gable]]:
		for i in 3:
			shape.set_color(part[3])
			shape.add_vertex(part[i])
	shape.generate_normals()
	var roof:=MeshInstance3D.new()
	roof.name=title
	roof.mesh=shape.commit()
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.roughness=.91
	roof.material_override=material
	roof.visibility_range_end=156.0 if low_power else 217.0
	add_child(roof,true)
	rail(high_left+Vector3.UP*.025,high_right+Vector3.UP*.025,.10,skin.darkened(.21))
	for line in (5 if slate_lines else 3):
		var pct := (line+1.0)/(6.0 if slate_lines else 4.0)
		rail(a.lerp(high_left,pct)+Vector3.UP*.035,c.lerp(high_right,pct)+Vector3.UP*.035,.039,skin.darkened(.18))
		rail(b.lerp(high_left,pct)+Vector3.UP*.035,d.lerp(high_right,pct)+Vector3.UP*.035,.039,skin.darkened(.22))

# Readable repairs only where a curb physically exists. The old paint loop
# ran through the real gaps at intersections and floated over the lower road.
const SIDEWALK_RUNS := [Vector2(8.2,34.3),Vector2(39.2,58.4),Vector2(62.2,68.3),Vector2(73.4,88.6),Vector2(93.8,103.7)]

func hood_has_curb(z: float, margin: float) -> bool:
	for run in SIDEWALK_RUNS:
		if -z>=run.x+margin and -z<=run.y-margin:
			return true
	return false

func dress_pavements() -> void:
	var dark_joint := Color("#777970")
	var pale_joint := Color("#bbb295")
	for side in [-1,1]:
		for i in 34:
			var z := -8.13-float(i)*2.78
			if not hood_has_curb(z,.83):
				continue
			var x := float(side)*5.70
			plate("Paving repairs",Vector3(x,.134,z),Vector2(.53,.83),dark_joint.lerp(pale_joint,float(i%5)*.11),0)
			plate("Brick edging",Vector3(x+.37*float(side),.138,z-.24),Vector2(.09,.71),pale_joint,0)
			if i%3==0:
				plate("Gutters",Vector3(side*4.80,.025,z-.53),Vector2(.22,.74),DARK)
				for k in 6:
					plate("Gutters",Vector3(side*4.80,.029,z-.79+.10*k),Vector2(.205,.031),METAL)
	for i in 9:
		var z := -14.8-float(i)*10.06
		var modulate_value := .78+float(i%3)*.06
		barrel(Vector3(-1.83*cos(float(i)*2.1),.064,z),Vector3(.67,.023,.67),DARK*Color(modulate_value,modulate_value,modulate_value),false)
		for k in 5:
			plate("Cover texture",Vector3(-1.83*cos(float(i)*2.1),.078,z-.20+.10*k),Vector2(.31,.029),METAL,.13)
	for s in [-1,1]:
		for i in 3:
			var z := -12.1-i*31.5
			if hood_has_curb(z,.65):
				prop("road_hydrant",Vector3(s*5.19,.126,z),Vector3(.33,.66,.37),.25*i,true)
	authored["Curb repairs skip junctions"]=SIDEWALK_RUNS.size()
