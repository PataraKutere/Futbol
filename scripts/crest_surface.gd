extends RefCounted
## Render-only cleanup of supplied, validated PNGs. Never modify source bytes or
## infer missing logos. Only a connected, nearly uniform, neutral border matte
## is eligible; interior white/black lettering and already transparent art stay.
const MAX_EDGE:=256
const BORDER_TOLERANCE:=0.105
static func prepared(original:Image)->Image:
	if original==null or original.is_empty(): return original
	var image:Image=original.duplicate()
	image.convert(Image.FORMAT_RGBA8)
	if image.detect_alpha()==Image.ALPHA_NONE:
		var w:=image.get_width()
		var h:=image.get_height()
		var corner:=image.get_pixel(0,0)
		var neutral:=maxf(corner.r,maxf(corner.g,corner.b))-minf(corner.r,minf(corner.g,corner.b))<0.075
		var luma:=corner.get_luminance()
		var flat:=neutral and (luma>0.78 or luma<0.13)
		for xy in [Vector2i(w-1,0),Vector2i(0,h-1),Vector2i(w-1,h-1)]:
			flat=flat and rgb_distance(image.get_pixelv(xy),corner)<BORDER_TOLERANCE*0.55
		if flat:
			var visited:=PackedByteArray()
			visited.resize(w*h)
			var queue:=PackedInt32Array()
			for x in w:
				for y in [0,h-1]:
					var at:int=y*w+x
					if not visited[at] and rgb_distance(image.get_pixel(x,y),corner)<BORDER_TOLERANCE:
						visited[at]=1
						queue.append(at)
			for y in h:
				for x in [0,w-1]:
					var at:int=y*w+x
					if not visited[at] and rgb_distance(image.get_pixel(x,y),corner)<BORDER_TOLERANCE:
						visited[at]=1
						queue.append(at)
			var head:=0
			while head<queue.size():
				var at:=queue[head]
				head+=1
				var x:=at%w
				var y:=at/w
				for v in [Vector2i(x-1,y),Vector2i(x+1,y),Vector2i(x,y-1),Vector2i(x,y+1)]:
					if v.x<0 or v.x>=w or v.y<0 or v.y>=h: continue
					var next:int=v.y*w+v.x
					if visited[next]!=0: continue
					visited[next]=2
					if rgb_distance(image.get_pixelv(v),corner)<BORDER_TOLERANCE:
						visited[next]=1
						queue.append(next)
			# A uniform image or a deliberate rectangular graphic is not
			# rewritten. Require a substantial but bounded exterior matte.
			var removed:=float(queue.size())/float(w*h)
			if removed>0.06 and removed<0.92:
				for index in queue:
					image.set_pixel(index%w,index/w,Color(0,0,0,0))
	# Keep real artwork aspect and trim only completely transparent margins.
	var used:=image.get_used_rect()
	if used.size.x>0 and used.size.y>0 and used!=Rect2i(0,0,image.get_width(),image.get_height()):
		image=image.get_region(used.grow(1).intersection(Rect2i(0,0,image.get_width(),image.get_height())))
	var scale:=minf(1.0,float(MAX_EDGE)/maxi(image.get_width(),image.get_height()))
	if scale<1.0: image.resize(maxi(1,roundi(image.get_width()*scale)),maxi(1,roundi(image.get_height()*scale)),Image.INTERPOLATE_LANCZOS)
	# Transparent RGB edges must carry adjacent crest colors, not white or
	# black matte, before linear/mipmap sampling on the tiny chest decal.
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return image

static func rgb_distance(a:Color,b:Color)->float:
	return Vector3(a.r-b.r,a.g-b.g,a.b-b.b).length()
