package foxlite.mesh;

import foxlite.material.FoxMaterial;

class FoxCapsuleMesh extends FoxMesh {
	public function new(radius:Float = 0.5, height:Float = 2, radialSegments:Int = 24, capSegments:Int = 8, _material:FoxMaterial = null, ?usage:Int) {
		super();
		material = _material;
		build(radius, height, radialSegments, capSegments, usage);
	}

	public function build(radius:Float, height:Float, radialSegments:Int, capSegments:Int, ?usage:Int) {
		final segments = radialSegments < 3 ? 3 : radialSegments;
		final caps = capSegments < 1 ? 1 : capSegments;
		final body = Math.max(0, height - radius * 2);
		final half = body / 2;
		final vertices:Array<Float> = [];
		final normals:Array<Float> = [];
		final uvs:Array<Float> = [];
		final indices:Array<Int> = [];
		final total = body + Math.PI * radius;

		final rings:Array<{y:Float, r:Float, ny:Float, nr:Float, v:Float}> = [];
		for(i in 0...caps + 1) {
			final a = Math.PI / 2 - (i / caps) * (Math.PI / 2);
			final ny = Math.sin(a);
			final nr = Math.cos(a);
			final arc = (Math.PI / 2 - a) * radius;
			rings.push({y: half + ny * radius, r: nr * radius, ny: ny, nr: nr, v: 1 - arc / total});
		}
		for(i in 0...caps + 1) {
			final a = -(i / caps) * (Math.PI / 2);
			final ny = Math.sin(a);
			final nr = Math.cos(a);
			final arc = Math.PI / 2 * radius + body + (-a) * radius;
			rings.push({y: -half + ny * radius, r: nr * radius, ny: ny, nr: nr, v: 1 - arc / total});
		}

		for(ring in rings) {
			for(i in 0...segments + 1) {
				final u = i / segments;
				final theta = u * Math.PI * 2;
				final sin = Math.sin(theta);
				final cos = Math.cos(theta);
				vertices.push(ring.r * sin);
				vertices.push(ring.y);
				vertices.push(ring.r * cos);
				normals.push(ring.nr * sin);
				normals.push(ring.ny);
				normals.push(ring.nr * cos);
				uvs.push(u);
				uvs.push(ring.v);
			}
		}

		final row = segments + 1;
		for(r in 0...rings.length - 1) {
			for(i in 0...segments) {
				final a = r * row + i;
				final b = (r + 1) * row + i;
				final c = b + 1;
				final d = a + 1;
				indices.push(a); indices.push(b); indices.push(d);
				indices.push(b); indices.push(c); indices.push(d);
			}
		}

		if(usage != null) bufferUsage = usage;
		setArrays(vertices, uvs, indices, material, normals, null, null, null, vertices.length / 3 > 65535);
		calculateBounds(vertices);
	}
}
