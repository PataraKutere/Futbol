extends RefCounted
## Godot 3D MultiMesh native layout: three row-major affine rows followed
## by optional float4 instance color. No transform, material or mesh change.
static func pack(transforms:Array,colors:Array=[])->PackedFloat32Array:
	var stride:=12 if colors.is_empty() else 16
	var buffer:=PackedFloat32Array()
	buffer.resize(transforms.size()*stride)
	for i in transforms.size():
		var t:Transform3D=transforms[i]
		var j:=i*stride
		buffer[j]=t.basis.x.x
		buffer[j+1]=t.basis.y.x
		buffer[j+2]=t.basis.z.x
		buffer[j+3]=t.origin.x
		buffer[j+4]=t.basis.x.y
		buffer[j+5]=t.basis.y.y
		buffer[j+6]=t.basis.z.y
		buffer[j+7]=t.origin.y
		buffer[j+8]=t.basis.x.z
		buffer[j+9]=t.basis.y.z
		buffer[j+10]=t.basis.z.z
		buffer[j+11]=t.origin.z
		if stride==16:
			var c:Color=colors[i]
			buffer[j+12]=c.r
			buffer[j+13]=c.g
			buffer[j+14]=c.b
			buffer[j+15]=c.a
	return buffer

static func reorder(source:PackedFloat32Array,stride:int,order:Array[int])->PackedFloat32Array:
	var output:=PackedFloat32Array()
	output.resize(source.size())
	for i in order.size():
		var read:=order[i]*stride
		var write:=i*stride
		for j in stride:
			output[write+j]=source[read+j]
	return output
