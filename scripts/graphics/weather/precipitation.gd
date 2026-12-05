extends Node3D
const BANK_SHADER := preload("res://assets/weather/precipitation.gdshader")

var rain: MultiMeshInstance3D
var flakes: MultiMeshInstance3D
var level := 0.
var sheltered := false
var shelter_timer:=0.
var shade:=1.
var rain_mix: AudioStreamPlayer
var wind_mix: AudioStreamPlayer
var thunder_player: AudioStreamPlayer
var diagnostics: Dictionary = {}

func setup(low: bool) -> void:
	name="WeatherAroundPlayer"
	rain=make_bank(false,420 if low else 760)
	flakes=make_bank(true,150 if low else 295)
	rain_mix=loop_player("Rain","res://assets/weather/rain.ogg")
	wind_mix=loop_player("Wind","res://assets/weather/wind.ogg")
	thunder_player=loop_player("Thunder","res://assets/weather/thunder.ogg",false)

func make_bank(snow: bool,count: int) -> MultiMeshInstance3D:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Two crossed soft cards per drop, with no particle-node allocation per drop.
	for axis in [Vector3.RIGHT,Vector3.BACK]:
		var radius := .093 if snow else .022
		var length_value := .102 if snow else .69
		var points := [
			-axis*radius-Vector3.UP*length_value,axis*radius-Vector3.UP*length_value,
			axis*radius+Vector3.UP*length_value,-axis*radius+Vector3.UP*length_value]
		var uv := [Vector2(0,1),Vector2.ONE,Vector2.RIGHT,Vector2.ZERO]
		for idx in [0,1,2,0,2,3]:
			mesh.set_uv(uv[idx])
			mesh.add_vertex(points[idx])
	mesh.generate_normals()
	var stream:=MultiMesh.new()
	stream.transform_format=MultiMesh.TRANSFORM_3D
	stream.use_custom_data=true
	stream.mesh=mesh.commit()
	stream.instance_count=count
	stream.custom_aabb=AABB(Vector3(-18.,-8.,-18.),Vector3(36.,23.,36.))
	stream.visible_instance_count=0
	var rng:=RandomNumberGenerator.new()
	rng.seed=348486 if snow else 753348
	for i in count:
		stream.set_instance_transform(i,Transform3D.IDENTITY)
		stream.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	var shader:=ShaderMaterial.new()
	shader.shader=BANK_SHADER
	shader.set_shader_parameter("snow",snow)
	var node:=MultiMeshInstance3D.new()
	node.name="Snow" if snow else "Rain"
	node.multimesh=stream
	node.material_override=shader
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.hide()
	return node

func loop_player(label: String,path: String,repeating := true) -> AudioStreamPlayer:
	var player:=AudioStreamPlayer.new()
	player.name=label
	var stream:=load(path) as AudioStreamOggVorbis
	if stream:
		stream=stream.duplicate() as AudioStreamOggVorbis
		stream.loop=repeating
		player.stream=stream
	player.volume_db=-65
	add_child(player)
	return player

func blend_track(player: AudioStreamPlayer,amount: float,volume: float,delta: float,sound: bool) -> void:
	var target: float = volume+linear_to_db(maxf(amount,.006)) if sound else -65.
	player.volume_db=lerpf(player.volume_db,maxf(target,-65.),1.-exp(-delta*2.4))
	if sound and amount>.022 and not player.playing and player.stream:
		player.play()
	elif (not sound or amount<.011) and player.playing and player.volume_db< -56.0:
		player.stop()

func play_thunder(amount: float, enabled: bool) -> void:
	if enabled and thunder_player.stream:
		thunder_player.volume_db=lerpf(-24.,-13.,amount)
		thunder_player.pitch_scale=lerpf(.91,1.05,amount)
		thunder_player.play()

func shelter(delta: float, where: Vector3) -> void:
	shelter_timer-=delta
	if shelter_timer>0.:
		return
	shelter_timer=.24
	var ray:=PhysicsRayQueryParameters3D.create(where+Vector3.UP*.15,where+Vector3.UP*22.0,1)
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	sheltered=not hit.is_empty()

func apply(delta: float, eye: Vector3, liquid: float, frozen: float, wind_dir: Vector2, wind_level: float,
		dark: float, clock: float, enabled: bool, cabin: bool) -> void:
	global_position=eye
	shelter(delta,eye)
	shade=lerpf(shade,0.0 if sheltered else 1.0,1.-exp(-delta*5.2))
	var drift:=wind_dir*(.23+wind_level*1.98)
	fill(rain,liquid*shade,drift,dark,clock,false)
	fill(flakes,frozen*shade,drift,dark,clock,true)
	blend_track(rain_mix,liquid*lerpf(.50,1.,shade)*(.50 if cabin else 1.),-15.,delta,enabled)
	blend_track(wind_mix,wind_level*.78*lerpf(.37,1.,shade)*(.48 if cabin else 1.),-22.,delta,enabled)
	diagnostics={"visible_rain":rain.multimesh.visible_instance_count,"visible_snow":flakes.multimesh.visible_instance_count,
		"sheltered":sheltered}

func fill(node: MultiMeshInstance3D,amount: float,drift: Vector2,dark: float,clock: float,snow: bool) -> void:
	node.visible=amount>.018
	node.multimesh.visible_instance_count=roundi(node.multimesh.instance_count*pow(clampf(amount,0.,1.),.66)) if node.visible else 0
	if not node.visible:
		return
	var finish:=node.material_override as ShaderMaterial
	finish.set_shader_parameter("wind",drift)
	finish.set_shader_parameter("time_of_weather",clock)
	finish.set_shader_parameter("density",lerpf(.25,.87,amount)*(1.-dark*.43))
	finish.set_shader_parameter("precip_color",Color("#eaf1f5").lerp(Color("#87a9c5"),dark*.72) if snow else Color("#b2ccda").lerp(Color("#719bb7"),dark*.70))
