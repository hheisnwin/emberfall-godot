class_name LowPoly
extends RefCounted
## Tiny static helpers for building low-poly meshes, materials and labels in code.
## Everything in the village (houses, fences, trees, props, characters) is built
## with these helpers, which keeps the project free of external model files and
## makes it easy to tweak shapes later. When you import real GLTF models, just
## drop them in as children next to the procedural ones.

static func mat(color: Color, roughness: float = 0.88, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

static func emissive(color: Color, energy: float = 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.6
	return m

static func box(parent: Node, pos: Vector3, size: Vector3, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func cylinder(parent: Node, pos: Vector3, radius_top: float, radius_bottom: float, height: float, material: Material, rot: Vector3 = Vector3.ZERO, segments: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius_top
	mesh.bottom_radius = radius_bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

## Cone pointing +Y (tip up).
static func cone(parent: Node, pos: Vector3, radius: float, height: float, material: Material, rot: Vector3 = Vector3.ZERO, segments: int = 12) -> MeshInstance3D:
	return cylinder(parent, pos, 0.0, radius, height, material, rot, segments)

static func sphere(parent: Node, pos: Vector3, radius: float, material: Material, scale_vec: Vector3 = Vector3.ONE, segments: int = 14) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = maxi(6, segments / 2)
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scale_vec
	parent.add_child(mi)
	return mi

## Hemisphere dome (top half of a sphere), used for hair/helmets.
static func hemisphere(parent: Node, pos: Vector3, radius: float, material: Material, scale_vec: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius
	mesh.is_hemisphere = true
	mesh.radial_segments = 14
	mesh.rings = 7
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scale_vec
	parent.add_child(mi)
	return mi

## Cylinder stretched between two points (fence rails, bow limbs, ropes...).
static func beam(parent: Node, a: Vector3, b: Vector3, radius: float, material: Material, segments: int = 8) -> MeshInstance3D:
	var dir := b - a
	var length := dir.length()
	if length < 0.001:
		return null
	var mi := cylinder(parent, (a + b) * 0.5, radius, radius, length, material, Vector3.ZERO, segments)
	mi.transform = Transform3D(basis_from_y(dir), (a + b) * 0.5)
	return mi

static func basis_from_y(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var ref := Vector3.FORWARD
	if absf(y.dot(ref)) > 0.92:
		ref = Vector3.RIGHT
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)

## Symmetric gable roof mesh (ridge along Z), built with explicit normals so
## it looks correct from every side. Origin is at the centre of the eaves.
static func gable_roof_mesh(width: float, height: float, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var hd := depth * 0.5
	var l0 := Vector3(-hw, 0, -hd)
	var l1 := Vector3(-hw, 0, hd)
	var r0 := Vector3(hw, 0, -hd)
	var r1 := Vector3(hw, 0, hd)
	var t0 := Vector3(0, height, -hd)
	var t1 := Vector3(0, height, hd)
	var n_left := Vector3(-height, hw, 0).normalized()
	var n_right := Vector3(height, hw, 0).normalized()
	_quad(st, l0, t0, t1, l1, n_left)
	_quad(st, r0, r1, t1, t0, n_right)
	_tri(st, l0, r0, t0, Vector3(0, 0, -1))
	_tri(st, r1, l1, t1, Vector3(0, 0, 1))
	_quad(st, l0, l1, r1, r0, Vector3(0, -1, 0))
	return st.commit()

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	st.set_normal(normal)
	st.add_vertex(a)
	st.set_normal(normal)
	st.add_vertex(b)
	st.set_normal(normal)
	st.add_vertex(c)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	_tri(st, a, b, c, normal)
	_tri(st, a, c, d, normal)

static func gable_roof(parent: Node, pos: Vector3, width: float, height: float, depth: float, material: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = gable_roof_mesh(width, height, depth)
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func label3d(parent: Node, text: String, pos: Vector3, pixel_size: float = 0.01, font_size: int = 64, color: Color = Color.WHITE, rot_y: float = 0.0, billboard: bool = false) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = rot_y
	l.font_size = font_size
	l.pixel_size = pixel_size
	l.modulate = color
	l.outline_size = 14
	l.outline_modulate = Color(0, 0, 0, 0.6)
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(l)
	return l

static func clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.free()
