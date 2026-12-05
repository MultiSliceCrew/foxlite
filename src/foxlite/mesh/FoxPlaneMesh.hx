package foxlite.mesh;

import foxlite.material.FoxMaterial;

/**
	A flat grid. `floor` lays it on the XZ plane facing up, otherwise it stands on the XY plane facing +Z.
	More segments help lighting and vertex effects look smooth across big surfaces.
**/
class FoxPlaneMesh extends FoxMesh {
	public function new(width:Float = 1, depth:Float = 1, widthSegments:Int = 1, depthSegments:Int = 1, floor:Bool = true, uvRepeat:Float = 1,
			_material:FoxMaterial = null, ?usage:Int) {
		super();
		material = _material;
		build(width, depth, widthSegments, depthSegments, floor, uvRepeat, usage);
	}

	public function build(width:Float, depth:Float, widthSegments:Int, depthSegments:Int, floor:Bool, uvRepeat:Float, ?usage:Int) {
		final gx = widthSegments < 1 ? 1 : widthSegments;
		final gy = depthSegments < 1 ? 1 : depthSegments;
		final vertices:Array<Float> = [];
		final normals:Array<Float> = [];
		final uvs:Array<Float> = [];
		final indices:Array<Int> = [];

		for(iy in 0...gy + 1) {
			final py = (iy / gy - 0.5) * -depth;
			for(ix in 0...gx + 1) {
				final px = (ix / gx - 0.5) * width;
				if(floor) {
					vertices.push(px); vertices.push(0); vertices.push(-py);
					normals.push(0); normals.push(1); normals.push(0);
				}
				else {
					vertices.push(px); vertices.push(py); vertices.push(0);
					normals.push(0); normals.push(0); normals.push(1);
				}
				uvs.push(ix / gx * uvRepeat);
				uvs.push((1 - iy / gy) * uvRepeat);
			}
		}

		final row = gx + 1;
		for(iy in 0...gy) {
			for(ix in 0...gx) {
				final a = ix + row * iy;
				final b = ix + row * (iy + 1);
				final c = ix + 1 + row * (iy + 1);
				final d = ix + 1 + row * iy;
				indices.push(a); indices.push(b); indices.push(d);
				indices.push(b); indices.push(c); indices.push(d);
			}
		}

		if(usage != null) bufferUsage = usage;
		setArrays(vertices, uvs, indices, material, normals, null, null, null, vertices.length / 3 > 65535);
		calculateBounds(vertices);
	}
}
