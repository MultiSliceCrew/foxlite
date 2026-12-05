package foxlite.math;

import foxlite.culling.BoundingBox;
import openfl.geom.Vector3D;

typedef FoxRayHit = {
	var object:Dynamic;
	var distance:Float;
	var point:Vector3D;
}

/**
	A ray in world space, for clicking or aiming at things in 3D.
**/
class FoxRay {
	public var origin:Vector3D;
	public var direction:Vector3D;

	public function new(?origin:Vector3D, ?direction:Vector3D) {
		this.origin = origin ?? new Vector3D();
		this.direction = direction ?? new Vector3D(0, 0, -1);
		normalizeDirection();
	}

	public function set(ox:Float, oy:Float, oz:Float, dx:Float, dy:Float, dz:Float):FoxRay {
		origin.setTo(ox, oy, oz);
		direction.setTo(dx, dy, dz);
		normalizeDirection();
		return this;
	}

	public function normalizeDirection():Void {
		final length = Math.sqrt(direction.x * direction.x + direction.y * direction.y + direction.z * direction.z);
		if(length > 0) direction.setTo(direction.x / length, direction.y / length, direction.z / length);
		direction.w = 0;
	}

	/**
		The point `distance` units along the ray.
	**/
	public function at(distance:Float, ?output:Vector3D):Vector3D {
		output ??= new Vector3D();
		output.setTo(origin.x + direction.x * distance, origin.y + direction.y * distance, origin.z + direction.z * distance);
		return output;
	}

	/**
		Distance to an axis aligned box given by its center and half size, or -1 when the ray misses it.
		Returns 0 when the ray starts inside the box.
	**/
	public function intersectBox(center:Vector3D, extents:Vector3D):Float {
		var near = Math.NEGATIVE_INFINITY;
		var far = Math.POSITIVE_INFINITY;
		for(axis in 0...3) {
			final o = axis == 0 ? origin.x : (axis == 1 ? origin.y : origin.z);
			final d = axis == 0 ? direction.x : (axis == 1 ? direction.y : direction.z);
			final c = axis == 0 ? center.x : (axis == 1 ? center.y : center.z);
			final e = axis == 0 ? extents.x : (axis == 1 ? extents.y : extents.z);
			final min = c - e;
			final max = c + e;
			if(Math.abs(d) < 1e-9) {
				if(o < min || o > max) return -1;
				continue;
			}
			var t1 = (min - o) / d;
			var t2 = (max - o) / d;
			if(t1 > t2) {
				final swap = t1;
				t1 = t2;
				t2 = swap;
			}
			if(t1 > near) near = t1;
			if(t2 < far) far = t2;
			if(near > far || far < 0) return -1;
		}
		return near < 0 ? 0 : near;
	}

	public inline function intersectBounds(box:BoundingBox):Float {
		return intersectBox(box.center, box.extents);
	}

	/**
		Distance to an infinite plane through `point` facing `normal`, or -1 when it is behind the ray or parallel to it.
	**/
	public function intersectPlane(point:Vector3D, normal:Vector3D):Float {
		final denom = normal.x * direction.x + normal.y * direction.y + normal.z * direction.z;
		if(Math.abs(denom) < 1e-9) return -1;
		final t = ((point.x - origin.x) * normal.x + (point.y - origin.y) * normal.y + (point.z - origin.z) * normal.z) / denom;
		return t < 0 ? -1 : t;
	}

	/**
		Distance to a sphere, or -1 when the ray misses it.
	**/
	public function intersectSphere(center:Vector3D, radius:Float):Float {
		final ox = origin.x - center.x;
		final oy = origin.y - center.y;
		final oz = origin.z - center.z;
		final b = ox * direction.x + oy * direction.y + oz * direction.z;
		final c = ox * ox + oy * oy + oz * oz - radius * radius;
		final h = b * b - c;
		if(h < 0) return -1;
		final s = Math.sqrt(h);
		final t = -b - s;
		if(t >= 0) return t;
		final t2 = -b + s;
		return t2 >= 0 ? 0 : -1;
	}

	/**
		Distance to a triangle, or -1 when the ray misses it. Both sides count.
	**/
	public function intersectTriangle(a:Vector3D, b:Vector3D, c:Vector3D):Float {
		final e1x = b.x - a.x, e1y = b.y - a.y, e1z = b.z - a.z;
		final e2x = c.x - a.x, e2y = c.y - a.y, e2z = c.z - a.z;
		final px = direction.y * e2z - direction.z * e2y;
		final py = direction.z * e2x - direction.x * e2z;
		final pz = direction.x * e2y - direction.y * e2x;
		final det = e1x * px + e1y * py + e1z * pz;
		if(Math.abs(det) < 1e-9) return -1;
		final inv = 1 / det;
		final tx = origin.x - a.x, ty = origin.y - a.y, tz = origin.z - a.z;
		final u = (tx * px + ty * py + tz * pz) * inv;
		if(u < 0 || u > 1) return -1;
		final qx = ty * e1z - tz * e1y;
		final qy = tz * e1x - tx * e1z;
		final qz = tx * e1y - ty * e1x;
		final v = (direction.x * qx + direction.y * qy + direction.z * qz) * inv;
		if(v < 0 || u + v > 1) return -1;
		final t = (e2x * qx + e2y * qy + e2z * qz) * inv;
		return t < 0 ? -1 : t;
	}
}
