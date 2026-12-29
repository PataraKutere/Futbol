extends Node
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
var dialog:ConfirmationDialog
var status:=Label.new()

static func slot_path(base:String,n:int)->String:
	return base if n==1 else base.get_basename()+"_"+str(n)+".json"

func _ready()->void:
	var bg:=ColorRect.new()
	bg.color=Color("#091c29")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	bg.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var list:=VBoxContainer.new()
	center.add_child(list)
	list.add_theme_constant_override("separation",16)
	var title:=Label.new()
	title.text="FUTBOL    /    Kariyer seç"
	title.add_theme_font_size_override("font_size",32)
	list.add_child(title)
	for i in range(1,4):
		var row:=HBoxContainer.new()
		list.add_child(row)
		var data:=Profile.load_saved(slot_path(Profile.FILE,i))
		var play:=Button.new()
		play.custom_minimum_size=Vector2(470,68)
		play.add_theme_font_size_override("font_size",21)
		play.text="%02d    %s"%[i,"Sıfırdan başla" if data.is_empty() else data.first+" "+data.last+"   •   Devam et"]
		play.clip_text=true
		play.modulate=Color("#70ead1")
		row.add_child(play)
		play.pressed.connect(open_slot.bind(i))
		if not data.is_empty():
			var reset:=Button.new()
			reset.text="Kariyeri sıfırla"
			reset.custom_minimum_size.x=162
			row.add_child(reset)
			reset.pressed.connect(confirm.bind(i,play,reset))
	list.add_child(status)

func open_slot(i:int)->void:
	Profile.save_path=slot_path(Profile.FILE,i)
	Career.save_path=slot_path(Career.FILE,i)
	Profile.current=Profile.load_saved(Profile.save_path)
	Career.current={}
	Career.session={}
	get_tree().change_scene_to_file("res://creator.tscn" if Profile.current.is_empty() else "res://career.tscn")

func confirm(i:int,play:Button,reset:Button)->void:
	dialog=ConfirmationDialog.new()
	add_child(dialog)
	dialog.title="Kariyeri sıfırla"
	dialog.dialog_text=play.text+"\nBu futbolcu ve tüm ilerlemesi silinecek."
	dialog.ok_button_text="Sil"
	dialog.cancel_button_text="Vazgeç"
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		var p:=slot_path(Profile.FILE,i)
		var c:=slot_path(Career.FILE,i)
		if not erase_slot(p,c):
			status.text="Kariyer silinemedi."
			return
		play.text="%02d    Sıfırdan başla"%i
		reset.queue_free()
	)
	dialog.popup_centered()

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(dialog):
		dialog.queue_free()

static func erase_slot(p:String,c:String)->bool:
	if DirAccess.rename_absolute(p,p+".reset")!=OK:
		return false
	if FileAccess.file_exists(c) and DirAccess.remove_absolute(c)!=OK:
		DirAccess.rename_absolute(p+".reset",p)
		return false
	DirAccess.remove_absolute(p+".reset")
	if FileAccess.file_exists(c+".match"):
		DirAccess.remove_absolute(c+".match")
	return true
