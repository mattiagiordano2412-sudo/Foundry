extends SceneTree
const Character := preload("res://scripts/island/place_language.gd")
var failures := 0
func _initialize() -> void: run.call_deferred()
func expect(ok: bool,label:String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)
func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var s:=current_scene
	var stats := {}
	for site: Dictionary in s.island.architecture_sites:
		var id: int=site.place
		if not stats.has(id):
			stats[id]={"number":0,"shops":0,"height":0.0,"families":{}}
		var accum: Dictionary=stats[id]
		accum.number+=1
		accum.shops+=int(site.retail)
		accum.height+=float(site.height)
		accum.families[site.family]=true
	for id: int in stats:
		var q: Dictionary=stats[id]
		q["mean_height"]=q.height/q.number
		q["shop_share"]=float(q.shops)/q.number
		print("PLACE ",id," n=",q.number," mean_height=",snappedf(q.mean_height,.01),
			" shop_share=",snappedf(q.shop_share,.01)," shapes=",q.families.size())
	var avenue: Dictionary=stats.get(Character.Place.OCEAN_AVENUE,{})
	var coast: Dictionary=stats.get(Character.Place.TERRACED_SHORE,{})
	var trade: Dictionary=stats.get(Character.Place.MARINA_WORKS,{})
	var homes: Dictionary=stats.get(Character.Place.MARINA_HOMES,{})
	expect(stats.size()>=9 and s.island.architecture_sites.size()>1100,"mass and use rules touch most urban areas, not just four landmarks")
	expect(avenue.get("number",0)>100 and coast.get("number",0)>20 and trade.get("number",0)>15 and homes.get("number",0)>30,
		"four coastal fabrics have enough ordinary buildings to change the experience")
	expect(avenue.get("mean_height",0)>coast.get("mean_height",100)+2.25 and avenue.get("mean_height",0)>trade.get("mean_height",100)+2.7,
		"approach avenues frame the shoreline rather than forming an identical wall of roofs")
	expect(homes.get("shop_share",1)<avenue.get("shop_share",0)*.62 and trade.get("shop_share",1)<coast.get("shop_share",0)*.85,
		"ordinary residential and working streets do not share the parade of shops")
	expect(s.fleet.cars.size()==30,"parking inventory survives and the map stays unified")
	print("PLACE_LANGUAGE_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
