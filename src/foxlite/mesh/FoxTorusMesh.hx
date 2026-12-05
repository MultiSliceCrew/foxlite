package foxlite.mesh;

import foxlite.material.FoxMaterial;

/**
	A ring shaped mesh lying on the XY plane.
**/
class FoxTorusMesh extends FoxMesh {
	public function new(radius:Float = 1, tube:Float = 0.35, radialSegments:Int = 16, tubularSegments:Int = 32, _material:FoxMaterial = null, ?usage:Int) {
		super();
		material = _material;
		build(radius, tube, radialSegments, tubularSegments, usage);
	}

	public function build(radius:Float, tube:Float, radialSegments:Int, tubularSegments:Int, ?usage:Int) {
		final rs = radialSegments < 3 ? 3 : radialSegments;
		final ts = tubularSegments < 3 ? 3 : tubularSegments;
		final vertices:Array<Float> = [];
		final normals:Array<Float> = [];
		final uvs:Array<Float> = [];
		final indices:Array<Int> = [];

		for(j in 0...rs + 1) {
			for(i in 0...ts + 1) {
				final u = i / ts * Math.PI * 2;
				final v = j / rs * Math.PI * 2;
				final x = (radius + tube * Math.cos(v)) * Math.cos(u);
				final y = (radius + tube * Math.cos(v)) * Math.sin(u);
				final z = tube * Math.sin(v);
				vertices.push(x); vertices.push(y); vertices.push(z);
				final cx = radius * Math.cos(u);
				final cy = radius * Math.sin(u);
				final nx = x - cx;
				final ny = y - cy;
				final length = Math.sqrt(nx * nx + ny * ny + z * z);
				normals.push(length == 0 ? 0 : nx / length);
				normals.push(length == 0 ? 0 : ny / length);
				normals.push(length == 0 ? 1 : z / length);
				uvs.push(i / ts);
				uvs.push(j / rs);
			}
		}

		final row = ts + 1;
		for(j in 1...rs + 1) {
			for(i in 1...ts + 1) {
				final a = row * j + i - 1;
				final b = row * (j - 1) + i - 1;
				final c = row * (j - 1) + i;
				final d = row * j + i;
				indices.push(a); indices.push(b); indices.push(d);
				indices.push(b); indices.push(c); indices.push(d);
			}
		}

		if(usage != null) bufferUsage = usage;
		setArrays(vertices, uvs, indices, material, normals, null, null, null, vertices.length / 3 > 65535);
		calculateBounds(vertices);
	}
}
