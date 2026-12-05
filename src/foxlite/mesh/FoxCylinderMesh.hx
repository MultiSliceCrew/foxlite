package foxlite.mesh;

import foxlite.material.FoxMaterial;

/**
	A cylinder along the Y axis. A top radius of 0 makes a cone.
**/
class FoxCylinderMesh extends FoxMesh {
	public function new(radiusTop:Float = 1, radiusBottom:Float = 1, height:Float = 2, radialSegments:Int = 24, capped:Bool = true,
			_material:FoxMaterial = null, ?usage:Int) {
		super();
		material = _material;
		build(radiusTop, radiusBottom, height, radialSegments, capped, usage);
	}

	public function build(radiusTop:Float, radiusBottom:Float, height:Float, radialSegments:Int, capped:Bool, ?usage:Int) {
		final segments = radialSegments < 3 ? 3 : radialSegments;
		final vertices:Array<Float> = [];
		final normals:Array<Float> = [];
		final uvs:Array<Float> = [];
		final indices:Array<Int> = [];
		final half = height / 2;
		final slope = height == 0 ? 0 : (radiusBottom - radiusTop) / height;

		for(row in 0...2) {
			final radius = row == 0 ? radiusTop : radiusBottom;
			final y = row == 0 ? half : -half;
			for(i in 0...segments + 1) {
				final u = i / segments;
				final theta = u * Math.PI * 2;
				final sin = Math.sin(theta);
				final cos = Math.cos(theta);
				vertices.push(radius * sin);
				vertices.push(y);
				vertices.push(radius * cos);
				final length = Math.sqrt(sin * sin + slope * slope + cos * cos);
				normals.push(sin / length);
				normals.push(slope / length);
				normals.push(cos / length);
				uvs.push(u);
				uvs.push(row == 0 ? 1 : 0);
			}
		}

		final row = segments + 1;
		for(i in 0...segments) {
			final a = i;
			final b = row + i;
			final c = row + i + 1;
			final d = i + 1;
			indices.push(a); indices.push(b); indices.push(d);
			indices.push(b); indices.push(c); indices.push(d);
		}

		if(capped) {
			for(top in [true, false]) {
				final radius = top ? radiusTop : radiusBottom;
				if(radius <= 0) continue;
				final y = top ? half : -half;
				final sign = top ? 1 : -1;
				final center = Std.int(vertices.length / 3);
				vertices.push(0); vertices.push(y); vertices.push(0);
				normals.push(0); normals.push(sign); normals.push(0);
				uvs.push(0.5); uvs.push(0.5);
				final start = center + 1;
				for(i in 0...segments + 1) {
					final theta = i / segments * Math.PI * 2;
					final sin = Math.sin(theta);
					final cos = Math.cos(theta);
					vertices.push(radius * sin); vertices.push(y); vertices.push(radius * cos);
					normals.push(0); normals.push(sign); normals.push(0);
					uvs.push(sin * 0.5 + 0.5); uvs.push(cos * 0.5 * sign + 0.5);
				}
				for(i in 0...segments) {
					if(top) {
						indices.push(start + i); indices.push(start + i + 1); indices.push(center);
					}
					else {
						indices.push(start + i + 1); indices.push(start + i); indices.push(center);
					}
				}
			}
		}

		if(usage != null) bufferUsage = usage;
		setArrays(vertices, uvs, indices, material, normals, null, null, null, vertices.length / 3 > 65535);
		calculateBounds(vertices);
	}
}
