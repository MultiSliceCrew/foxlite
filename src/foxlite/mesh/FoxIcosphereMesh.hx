package foxlite.mesh;

import foxlite.material.FoxMaterial;

class FoxIcosphereMesh extends FoxMesh {
	public function new(radius:Float = 1, subdivisions:Int = 2, _material:FoxMaterial = null, ?usage:Int) {
		super();
		material = _material;
		build(radius, subdivisions, usage);
	}

	public function build(radius:Float, subdivisions:Int, ?usage:Int) {
		final t = (1 + Math.sqrt(5)) / 2;
		final points:Array<Array<Float>> = [
			[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0],
			[0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t],
			[t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]
		];
		for(p in points) normalize(p);
		var faces:Array<Int> = [
			0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11,
			1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
			3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9,
			4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1
		];

		final levels = subdivisions < 0 ? 0 : (subdivisions > 6 ? 6 : subdivisions);
		for(_ in 0...levels) {
			final cache = new Map<String, Int>();
			final next:Array<Int> = [];
			inline function mid(a:Int, b:Int):Int {
				final key = a < b ? '$a-$b' : '$b-$a';
				var idx = cache.get(key);
				if(idx == null) {
					final pa = points[a];
					final pb = points[b];
					final p = [(pa[0] + pb[0]) / 2, (pa[1] + pb[1]) / 2, (pa[2] + pb[2]) / 2];
					normalize(p);
					idx = points.length;
					points.push(p);
					cache.set(key, idx);
				}
				return idx;
			}
			var i = 0;
			while(i < faces.length) {
				final a = faces[i];
				final b = faces[i + 1];
				final c = faces[i + 2];
				final ab = mid(a, b);
				final bc = mid(b, c);
				final ca = mid(c, a);
				next.push(a); next.push(ab); next.push(ca);
				next.push(b); next.push(bc); next.push(ab);
				next.push(c); next.push(ca); next.push(bc);
				next.push(ab); next.push(bc); next.push(ca);
				i += 3;
			}
			faces = next;
		}

		final vertices:Array<Float> = [];
		final normals:Array<Float> = [];
		final uvs:Array<Float> = [];
		final indices:Array<Int> = [];
		var i = 0;
		while(i < faces.length) {
			final us:Array<Float> = [];
			for(k in 0...3) {
				final p = points[faces[i + k]];
				us.push(0.5 + Math.atan2(p[2], p[0]) / (Math.PI * 2));
			}
			final maxU = Math.max(us[0], Math.max(us[1], us[2]));
			for(k in 0...3) {
				final p = points[faces[i + k]];
				var u = us[k];
				if(maxU - u > 0.5) u += 1;
				vertices.push(p[0] * radius); vertices.push(p[1] * radius); vertices.push(p[2] * radius);
				normals.push(p[0]); normals.push(p[1]); normals.push(p[2]);
				uvs.push(u);
				uvs.push(0.5 + Math.asin(Math.max(-1, Math.min(1, p[1]))) / Math.PI);
				indices.push(indices.length);
			}
			i += 3;
		}

		if(usage != null) bufferUsage = usage;
		setArrays(vertices, uvs, indices, material, normals, null, null, null, vertices.length / 3 > 65535);
		calculateBounds(vertices);
	}

	static function normalize(p:Array<Float>) {
		final l = Math.sqrt(p[0] * p[0] + p[1] * p[1] + p[2] * p[2]);
		if(l == 0) return;
		p[0] /= l; p[1] /= l; p[2] /= l;
	}
}
