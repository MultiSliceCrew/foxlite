package foxlite.mesh;

import foxlite.material.FoxMaterial;

class FoxRingMesh extends FoxMesh {
	public function new(innerRadius:Float = 0.5, outerRadius:Float = 1, segments:Int = 32, thetaStart:Float = 0, thetaLength:Float = 6.283185307179586,
			_material:FoxMaterial = null, ?usage:Int) {
		super();
		material = _material;
		build(innerRadius, outerRadius, segments, thetaStart, thetaLength, usage);
	}

	public function build(innerRadius:Float, outerRadius:Float, segments:Int, thetaStart:Float, thetaLength:Float, ?usage:Int) {
		final seg = segments < 3 ? 3 : segments;
		final vertices:Array<Float> = [];
		final normals:Array<Float> = [];
		final uvs:Array<Float> = [];
		final indices:Array<Int> = [];

		for(i in 0...seg + 1) {
			final theta = thetaStart + i / seg * thetaLength;
			final cos = Math.cos(theta);
			final sin = Math.sin(theta);
			for(r in [innerRadius, outerRadius]) {
				vertices.push(cos * r); vertices.push(0); vertices.push(sin * r);
				normals.push(0); normals.push(1); normals.push(0);
				final k = outerRadius == 0 ? 0 : r / outerRadius;
				uvs.push(cos * k * 0.5 + 0.5);
				uvs.push(sin * k * 0.5 + 0.5);
			}
		}

		for(i in 0...seg) {
			final a = i * 2;
			final b = a + 1;
			final c = a + 3;
			final d = a + 2;
			indices.push(a); indices.push(d); indices.push(b);
			indices.push(b); indices.push(d); indices.push(c);
		}

		if(usage != null) bufferUsage = usage;
		setArrays(vertices, uvs, indices, material, normals, null, null, null, vertices.length / 3 > 65535);
		calculateBounds(vertices);
	}
}
