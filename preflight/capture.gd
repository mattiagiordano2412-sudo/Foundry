extends SceneTree
const Progress = preload("res://scripts/story/prologue_progress.gd")
var w: Node3D
var failures := 0
func _initialize(): run.call_deferred()
func expect(b:bool, what:String):
 print(("PASS " if b else "FAIL "),what)
 failures += int(not b)
func touch(p:Vector2,id:int,down:bool):
 var ev:=InputEventScreenTouch.new()
 ev.position=p
 ev.index=id
 ev.pressed=down
 root.push_input(ev,true)
func wait_for(pred:Callable, n:int)->bool:
 for i in n:
  if pred.call(): return true
  await physics_frame
 return pred.call()
func run():
 root.size=Vector2i(1280,720)
 root.content_scale_size=root.size
 expect(not FileAccess.file_exists(Progress.SAVE_PATH),"isolated profile")
 Progress.save_chapter(Progress.Chapter.BASE, Vector3(33,3.184,176), &"duke")
 change_scene_to_file(Progress.WORLD)
 await scene_changed
 w=current_scene
 for i in 130: await physics_frame
 w.hud.desktop=false
 w.control.desktop=false
 w.hud.layout()
 var c: Node3D=w.chapter
 var a: CharacterBody3D=w.hero
 c.find_bases()
 var door:Vector3=c.bases.get(&"duke", Vector3.INF)
 print("DOOR ",door," player ",a.global_position)
 expect(w.scene_file_path=="res://scenes/island/unhinged.tscn" and door.distance_to(Vector3(33,3.184,171.4))<.10,"real island and authored Duke door")
 var workshop:Node3D=w.stage.find_child("07_workshop_block",true,false)
 expect(is_instance_valid(workshop),"existing workshop node in the real Hood")
 if is_instance_valid(workshop): print("WORKSHOP ",workshop.get_path()," ",workshop.global_position)
 var at:=door+Vector3.BACK*3.1
 var q:=PhysicsRayQueryParameters3D.create(at+Vector3.UP,at-Vector3.UP*2,1)
 var floor_hit:=w.get_world_3d().direct_space_state.intersect_ray(q)
 expect(not floor_hit.is_empty(),"ground on the real Duke approach")
 if floor_hit.is_empty(): quit(failures);return
 a.reset_at(Vector3(floor_hit.position)+Vector3.UP*.04)
 for i in 14: await physics_frame
 var start:=a.global_position
 var home:Vector2=w.hud.joy_home
 touch(home,3,true)
 for i in 34:
  if a.global_position.distance_to(door)<1.9: break
  var offset:Vector3=(door-a.global_position).slide(Vector3.UP).rotated(Vector3.UP,-float(w.camera.yaw))
  var event:=InputEventScreenDrag.new()
  event.index=3
  event.position=home-Vector2(offset.x,offset.z).normalized()*55.
  root.push_input(event,true)
  await physics_frame
 touch(home,3,false)
 expect(a.global_position.distance_to(door)<start.distance_to(door)-.35,"touch walking closes distance to the real base")
 expect(await wait_for(func():return not w.hud.mission_brief[2].is_empty(),30),"real welcome prompt")
 var point:Vector2=w.hud.mission_button().get_center()
 touch(point,6,true)
 await physics_frame
 touch(point,6,false)
 expect(await wait_for(func():return c.phase==Progress.Chapter.COMPLETE,480),"real welcome reaches chapter complete")
 var available:=await wait_for(func():return not w.control.blocked and c.caption_time<=0.01 and c.offer_step<0,1300)
 print("GATE ",available," blocked=",w.control.blocked," receiver=", is_instance_valid(c.base_actor)," caption=",c.caption_time," offer=",c.offer_step," photo=",c.photo.visible," saved=",Progress.read_chapter().faction)
 expect(available and not c.photo.visible and Progress.read_chapter().faction==&"duke","post-welcome start is free with no photo")
 if failures==0:
  var extension := DukeExtension.new()
  w.add_child(extension)
  expect(extension.bind(w),"editable GDScript connects to the packed game")
 if failures==0:
  for i in 12: await physics_frame
  RenderingServer.render_loop_enabled=true
  for i in 4: await RenderingServer.frame_post_draw
  var capture := OS.get_environment("DUKE_CAPTURE")
  if capture.is_empty(): capture = "/tmp/Hood-163-base-Duke.png"
  var saved:=root.get_texture().get_image().save_png(capture)
  expect(saved==OK,"saved original Hood viewport")
 quit(failures)

# Replace this probe with new mission code, not a second map.
class DukeExtension extends Node:
 func bind(world:Node3D)->bool:
  var director:Node3D=world.chapter
  return world.scene_file_path=="res://scenes/island/unhinged.tscn" and director.phase==10 and director.faction==&"duke" and not world.control.blocked
