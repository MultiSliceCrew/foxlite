package foxlite.image;

import foxlite.material.FoxMaterial;
import foxlite.mesh.FoxMesh;
import openfl.display.BitmapData;

/**
	Meshes made from an image: a flat card sized to the picture, a relief that pushes the picture out by a depth map,
	and a thick cutout that extrudes the opaque shape of the picture.
	They stand on the XY plane facing +Z, centered on the origin, with the top of the picture up.
**/
class FoxImageMesh extends FoxMesh {
	public var imageWidth(default, null):Float = 0;
	public var imageHeight(default, null):Float = 0;

	public function new(?material_:FoxMaterial) {
		super(material_);
		material = material_;
	}

	/**
		A flat card with the aspect of the picture. `pixelSize` is the world size of one pixel.
	**/
	public static function flat(bitmap:BitmapData, pixelSize:Float = 0.01, segments:Int = 1, ?material_:FoxMaterial, ?usage:Int):FoxImageMesh {
		final mesh = new FoxImageMesh(material_);
		mesh.buildGrid(bitmap.width * pixelSize, bitmap.height * pixelSize, segments, segments, null, usage);
		return mesh;
	}

	/**
		A relief: every vertex moves toward the camera by the depth of its pixel, so the picture looks 3D when the camera turns.
		Without `depthMap`, the depth comes from the brightness of the picture. White is near and black is far, unless `invert` is set.
		Transparent pixels stay at the back.
	**/
	public static function relief(bitmap:BitmapData, ?depthMap:BitmapData, depth:Float = 0.5, pixelSize:Float = 0.01, segments:Int = 96, invert:Bool = false,
			smoothing:Int = 1, ?material_:FoxMaterial, ?usage:Int):FoxImageMesh {
		final source = depthMap ?? bitmap;
		final gx = segmentsFor(bitmap, segments, true);
		final gy = segmentsFor(bitmap, segments, false);
		final samples = sampleDepth(source, bitmap, gx + 1, gy + 1, invert);
		final smooth = smoothing > 0 ? blur(samples, gx + 1, gy + 1, smoothing) : samples;
		final mesh = new FoxImageMesh(material_);
		mesh.buildGrid(bitmap.width * pixelSize, bitmap.height * pixelSize, gx, gy, (ix, iy) -> smooth[iy * (gx + 1) + ix] * depth, usage);
		return mesh;
	}

	/**
		A thick cutout: the opaque part of the picture becomes a solid with the picture on the front and the back and walls along its edges.
		`resolution` is how many cells the longer side is split into; more cells follow the outline more closely.
	**/
	public static function extruded(bitmap:BitmapData, thickness:Float = 0.1, pixelSize:Float = 0.01, resolution:Int = 64, alphaThreshold:Float = 0.5,
			backFace:Bool = true, ?material_:FoxMaterial, ?usage:Int):FoxImageMesh {
		final mesh = new FoxImageMesh(material_);
		mesh.buildExtruded(bitmap, thickness, pixelSize, resolution, alphaThreshold, backFace, usage);
		return mesh;
	}

	static function segmentsFor(bitmap:BitmapData, segments:Int, horizontal:Bool):Int {
		final longest = Math.max(bitmap.width, bitmap.height);
		final side = horizontal ? bitmap.width : bitmap.height;
		return Std.int(Math.max(1, Math.round(Math.max(1, segments) * side / longest)));
	}

	static function luminance(color:Int):Float {
		return (((color >> 16) & 0xFF) * 0.2126 + ((color >> 8) & 0xFF) * 0.7152 + (color & 0xFF) * 0.0722) / 255;
	}

	static function sampleDepth(source:BitmapData, image:BitmapData, columns:Int, rows:Int, invert:Bool):Array<Float> {
		final result:Array<Float> = [];
		for (iy in 0...rows) {
			final v = rows > 1 ? iy / (rows - 1) : 0;
			for (ix in 0...columns) {
				final u = columns > 1 ? ix / (columns - 1) : 0;
				final alpha = ((image.getPixel32(Std.int(u * (image.width - 1)), Std.int(v * (image.height - 1))) >>> 24) & 0xFF) / 255;
				var value = luminance(source.getPixel32(Std.int(u * (source.width - 1)), Std.int(v * (source.height - 1))));
				if (invert) value = 1 - value;
				result.push(value * alpha);
			}
		}
		return result;
	}

	static function blur(values:Array<Float>, columns:Int, rows:Int, radius:Int):Array<Float> {
		var current = values;
		for (_ in 0...radius) {
			final next:Array<Float> = [];
			for (iy in 0...rows) {
				for (ix in 0...columns) {
					var sum = 0.0;
					var count = 0;
					for (oy in -1...2) {
						final y = iy + oy;
						if (y < 0 || y >= rows) continue;
						for (ox in -1...2) {
							final x = ix + ox;
							if (x < 0 || x >= columns) continue;
							sum += current[y * columns + x];
							count++;
						}
					}
					next.push(sum / count);
				}
			}
			current = next;
		}
		return current;
	}

	/**
		Builds a grid of `columns` by `rows` cells, with `height(ix, iy)` pushing each vertex toward +Z.
	**/
	public function buildGrid(width:Float, height:Float, columns:Int, rows:Int, ?heightAt:(ix:Int, iy:Int) -> Float, ?usage:Int) {
		final gx = columns < 1 ? 1 : columns;
		final gy = rows < 1 ? 1 : rows;
		imageWidth = width;
		imageHeight = height;
		final vertices:Array<Float> = [];
		final uvs:Array<Float> = [];
		final indices:Array<Int> = [];
		final depths:Array<Float> = [];

		for (iy in 0...gy + 1) {
			final y = (0.5 - iy / gy) * height;
			for (ix in 0...gx + 1) {
				final x = (ix / gx - 0.5) * width;
				final z = heightAt != null ? heightAt(ix, iy) : 0;
				depths.push(z);
				vertices.push(x); vertices.push(y); vertices.push(z);
				uvs.push(ix / gx); uvs.push(iy / gy);
			}
		}

		final row = gx + 1;
		for (iy in 0...gy) {
			for (ix in 0...gx) {
				final a = ix + row * iy;
				final b = ix + row * (iy + 1);
				final c = ix + 1 + row * (iy + 1);
				final d = ix + 1 + row * iy;
				indices.push(a); indices.push(b); indices.push(d);
				indices.push(b); indices.push(c); indices.push(d);
			}
		}

		final normals:Array<Float> = [];
		final sx = width / gx;
		final sy = height / gy;
		inline function depthAt(ix:Int, iy:Int):Float {
			final cx = ix < 0 ? 0 : (ix > gx ? gx : ix);
			final cy = iy < 0 ? 0 : (iy > gy ? gy : iy);
			return depths[cy * row + cx];
		}
		for (iy in 0...gy + 1) {
			for (ix in 0...gx + 1) {
				final nx = (depthAt(ix - 1, iy) - depthAt(ix + 1, iy)) / (2 * sx);
				final ny = (depthAt(ix, iy + 1) - depthAt(ix, iy - 1)) / (2 * sy);
				final length = Math.sqrt(nx * nx + ny * ny + 1);
				normals.push(nx / length); normals.push(ny / length); normals.push(1 / length);
			}
		}

		if (usage != null) bufferUsage = usage;
		setArrays(vertices, uvs, indices, material, normals, null, null, null, vertices.length / 3 > 65535);
		calculateBounds(vertices);
	}

	public function buildExtruded(bitmap:BitmapData, thickness:Float, pixelSize:Float, resolution:Int, alphaThreshold:Float, backFace:Bool, ?usage:Int) {
		final longest = Math.max(bitmap.width, bitmap.height);
		final cell = Math.max(1, longest / Math.max(1, resolution));
		final columns = Std.int(Math.max(1, Math.ceil(bitmap.width / cell)));
		final rows = Std.int(Math.max(1, Math.ceil(bitmap.height / cell)));
		final width = bitmap.width * pixelSize;
		final height = bitmap.height * pixelSize;
		imageWidth = width;
		imageHeight = height;
		final front = thickness / 2;
		final back = -thickness / 2;
		final threshold = Std.int(Math.max(0, Math.min(1, alphaThreshold)) * 255);

		final solid:Array<Bool> = [];
		for (cy in 0...rows) {
			for (cx in 0...columns) {
				var filled = false;
				final x0 = Std.int(cx * cell);
				final y0 = Std.int(cy * cell);
				final x1 = Std.int(Math.min(bitmap.width, (cx + 1) * cell));
				final y1 = Std.int(Math.min(bitmap.height, (cy + 1) * cell));
				final step = Std.int(Math.max(1, (x1 - x0) / 3));
				var y = y0;
				while (y < y1 && !filled) {
					var x = x0;
					while (x < x1) {
						if (((bitmap.getPixel32(x, y) >>> 24) & 0xFF) > threshold) {
							filled = true;
							break;
						}
						x += step;
					}
					y += step;
				}
				solid.push(filled);
			}
		}

		inline function isSolid(cx:Int, cy:Int):Bool {
			return cx >= 0 && cy >= 0 && cx < columns && cy < rows && solid[cy * columns + cx];
		}

		final vertices:Array<Float> = [];
		final uvs:Array<Float> = [];
		final normals:Array<Float> = [];
		final indices:Array<Int> = [];

		function quad(ax:Float, ay:Float, az:Float, bx:Float, by:Float, bz:Float, cx:Float, cy:Float, cz:Float, dx:Float, dy:Float, dz:Float, u0:Float,
				v0:Float, u1:Float, v1:Float, nx:Float, ny:Float, nz:Float) {
			final start = Std.int(vertices.length / 3);
			vertices.push(ax); vertices.push(ay); vertices.push(az);
			vertices.push(bx); vertices.push(by); vertices.push(bz);
			vertices.push(cx); vertices.push(cy); vertices.push(cz);
			vertices.push(dx); vertices.push(dy); vertices.push(dz);
			uvs.push(u0); uvs.push(v0);
			uvs.push(u1); uvs.push(v0);
			uvs.push(u1); uvs.push(v1);
			uvs.push(u0); uvs.push(v1);
			for (_ in 0...4) {
				normals.push(nx); normals.push(ny); normals.push(nz);
			}
			indices.push(start); indices.push(start + 3); indices.push(start + 1);
			indices.push(start + 1); indices.push(start + 3); indices.push(start + 2);
		}

		final cw = width / columns;
		final ch = height / rows;
		for (cy in 0...rows) {
			for (cx in 0...columns) {
				if (!isSolid(cx, cy)) continue;
				final left = -width / 2 + cx * cw;
				final right = left + cw;
				final top = height / 2 - cy * ch;
				final bottom = top - ch;
				final u0 = cx / columns;
				final u1 = (cx + 1) / columns;
				final v0 = cy / rows;
				final v1 = (cy + 1) / rows;
				final vm = (v0 + v1) / 2;

				quad(left, top, front, right, top, front, right, bottom, front, left, bottom, front, u0, v0, u1, v1, 0, 0, 1);
				if (backFace) quad(right, top, back, left, top, back, left, bottom, back, right, bottom, back, u1, v0, u0, v1, 0, 0, -1);

				if (!isSolid(cx, cy - 1)) quad(left, top, back, right, top, back, right, top, front, left, top, front, u0, v0, u1, v0, 0, 1, 0);
				if (!isSolid(cx, cy + 1)) quad(left, bottom, front, right, bottom, front, right, bottom, back, left, bottom, back, u0, v1, u1, v1, 0, -1, 0);
				if (!isSolid(cx - 1, cy)) quad(left, top, back, left, top, front, left, bottom, front, left, bottom, back, u0, vm, u0, vm, -1, 0, 0);
				if (!isSolid(cx + 1, cy)) quad(right, top, front, right, top, back, right, bottom, back, right, bottom, front, u1, vm, u1, vm, 1, 0, 0);
			}
		}

		if (vertices.length == 0) {
			vertices.push(0); vertices.push(0); vertices.push(0);
			uvs.push(0); uvs.push(0);
			normals.push(0); normals.push(0); normals.push(1);
			indices.push(0); indices.push(0); indices.push(0);
		}

		if (usage != null) bufferUsage = usage;
		setArrays(vertices, uvs, indices, material, normals, null, null, null, vertices.length / 3 > 65535);
		calculateBounds(vertices);
	}
}
