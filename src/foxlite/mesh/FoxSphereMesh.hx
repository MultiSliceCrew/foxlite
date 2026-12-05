package foxlite.mesh;

import foxlite.material.FoxMaterial;

/**
	A UV sphere. More segments make it rounder but cost more vertices.
**/
class FoxSphereMesh extends FoxMesh {
	public function new(radius:Float = 1, widthSegments:Int = 24, heightSegments:Int = 16, _material:FoxMaterial = null, ?usage:Int) {
		super();
		material = _material;
		build(radius, widthSegments, heightSegments, usage);
	}

	public function build(radius:Float, widthSegments:Int, heightSegments:Int, ?usage:Int) {
		final ws = widthSegments < 3 ? 3 : widthSegments;
		final hs = heightSegments < 2 ? 2 : heightSegments;
		final vertices:Array<Float> = [];
		final normals:Array<Float> = [];
		final uvs:Array<Float> = [];
		final indices:Array<Int> = [];

		for(iy in 0...hs + 1) {
			final v = iy / hs;
			for(ix in 0...ws + 1) {
				final u = ix / ws;
				final nx = -Math.cos(u * Math.PI * 2) * Math.sin(v * Math.PI);
				final ny = Math.cos(v * Math.PI);
				final nz = Math.sin(u * Math.PI * 2) * Math.sin(v * Math.PI);
				vertices.push(nx * radius);
				vertices.push(ny * radius);
				vertices.push(nz * radius);
				normals.push(nx);
				normals.push(ny);
				normals.push(nz);
				uvs.push(u);
				uvs.push(1 - v);
			}
		}

		final row = ws + 1;
		for(iy in 0...hs) {
			for(ix in 0...ws) {
				final a = iy * row + ix + 1;
				final b = iy * row + ix;
				final c = (iy + 1) * row + ix;
				final d = (iy + 1) * row + ix + 1;
				if(iy != 0) {
					indices.push(a); indices.push(b); indices.push(d);
				}
				if(iy != hs - 1) {
					indices.push(b); indices.push(c); indices.push(d);
				}
			}
		}

		if(usage != null) bufferUsage = usage;
		setArrays(vertices, uvs, indices, material, normals, null, null, null, vertices.length / 3 > 65535);
		calculateBounds(vertices);
	}
}
