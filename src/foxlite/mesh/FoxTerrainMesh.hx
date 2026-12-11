package foxlite.mesh;

import foxlite.material.FoxMaterial;
import openfl.display.BitmapData;

class FoxTerrainMesh extends FoxMesh {
	public var widthSegments(default, null):Int;
	public var depthSegments(default, null):Int;
	public var width(default, null):Float;
	public var depth(default, null):Float;
	public var heights(default, null):Array<Float> = [];

	public function new(width:Float = 10, depth:Float = 10, widthSegments:Int = 32, depthSegments:Int = 32, ?heightFunc:(x:Float, z:Float) -> Float,
			uvRepeat:Float = 1, _material:FoxMaterial = null, ?usage:Int) {
		super();
		material = _material;
		build(width, depth, widthSegments, depthSegments, heightFunc, uvRepeat, usage);
	}

	public static function fromBitmap(bitmap:BitmapData, width:Float = 10, depth:Float = 10, maxHeight:Float = 2, segments:Int = 64, uvRepeat:Float = 1,
			_material:FoxMaterial = null, ?usage:Int):FoxTerrainMesh {
		final bw = bitmap.width;
		final bh = bitmap.height;
		return new FoxTerrainMesh(width, depth, segments, segments, (x, z) -> {
			final px = Std.int(Math.min(bw - 1, Math.max(0, (x / width + 0.5) * (bw - 1))));
			final pz = Std.int(Math.min(bh - 1, Math.max(0, (z / depth + 0.5) * (bh - 1))));
			final c = bitmap.getPixel(px, pz);
			final l = (((c >> 16) & 0xFF) * 0.2126 + ((c >> 8) & 0xFF) * 0.7152 + (c & 0xFF) * 0.0722) / 255;
			return l * maxHeight;
		}, uvRepeat, _material, usage);
	}

	public function build(width:Float, depth:Float, widthSegments:Int, depthSegments:Int, ?heightFunc:(x:Float, z:Float) -> Float, uvRepeat:Float = 1,
			?usage:Int) {
		final gx = widthSegments < 1 ? 1 : widthSegments;
		final gz = depthSegments < 1 ? 1 : depthSegments;
		this.widthSegments = gx;
		this.depthSegments = gz;
		this.width = width;
		this.depth = depth;
		heights = [];

		final vertices:Array<Float> = [];
		final uvs:Array<Float> = [];
		final indices:Array<Int> = [];

		for(iz in 0...gz + 1) {
			final z = (iz / gz - 0.5) * depth;
			for(ix in 0...gx + 1) {
				final x = (ix / gx - 0.5) * width;
				final y = heightFunc != null ? heightFunc(x, z) : 0;
				heights.push(y);
				vertices.push(x); vertices.push(y); vertices.push(z);
				uvs.push(ix / gx * uvRepeat);
				uvs.push((1 - iz / gz) * uvRepeat);
			}
		}

		final row = gx + 1;
		for(iz in 0...gz) {
			for(ix in 0...gx) {
				final a = ix + row * iz;
				final b = ix + row * (iz + 1);
				final c = ix + 1 + row * (iz + 1);
				final d = ix + 1 + row * iz;
				indices.push(a); indices.push(b); indices.push(d);
				indices.push(b); indices.push(c); indices.push(d);
			}
		}

		final normals:Array<Float> = [];
		final sx = width / gx;
		final sz = depth / gz;
		for(iz in 0...gz + 1) {
			for(ix in 0...gx + 1) {
				final hl = heightAt(ix - 1, iz);
				final hr = heightAt(ix + 1, iz);
				final hd = heightAt(ix, iz - 1);
				final hu = heightAt(ix, iz + 1);
				var nx = (hl - hr) / (2 * sx);
				var ny = 1.0;
				var nz = (hd - hu) / (2 * sz);
				final l = Math.sqrt(nx * nx + ny * ny + nz * nz);
				normals.push(nx / l); normals.push(ny / l); normals.push(nz / l);
			}
		}

		if(usage != null) bufferUsage = usage;
		setArrays(vertices, uvs, indices, material, normals, null, null, null, vertices.length / 3 > 65535);
		calculateBounds(vertices);
	}

	public function heightAt(ix:Int, iz:Int):Float {
		final cx = ix < 0 ? 0 : (ix > widthSegments ? widthSegments : ix);
		final cz = iz < 0 ? 0 : (iz > depthSegments ? depthSegments : iz);
		return heights[cz * (widthSegments + 1) + cx] ?? 0;
	}

	public function sampleHeight(x:Float, z:Float):Float {
		final fx = (x / width + 0.5) * widthSegments;
		final fz = (z / depth + 0.5) * depthSegments;
		final ix = Math.floor(fx);
		final iz = Math.floor(fz);
		final tx = fx - ix;
		final tz = fz - iz;
		final h00 = heightAt(ix, iz);
		final h10 = heightAt(ix + 1, iz);
		final h01 = heightAt(ix, iz + 1);
		final h11 = heightAt(ix + 1, iz + 1);
		final top = h00 + (h10 - h00) * tx;
		final bottom = h01 + (h11 - h01) * tx;
		return top + (bottom - top) * tz;
	}
}
