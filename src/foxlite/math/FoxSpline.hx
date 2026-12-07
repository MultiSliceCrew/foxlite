package foxlite.math;

import openfl.geom.Vector3D;

/**
	A smooth Catmull-Rom curve through a list of points, with even speed lookups by distance.
**/
class FoxSpline {
	public var points(default, null):Array<Vector3D> = [];
	public var closed(default, set):Bool;

	/**
		0 is uniform, 0.5 is centripetal and 1 is chordal.
	**/
	public var alpha(default, set):Float = 0.5;

	/**
		Samples per segment for the length table.
	**/
	public var samplesPerSegment(default, set):Int = 24;

	public var length(get, never):Float;

	var lengths:Array<Float> = [];
	var dirty:Bool = true;
	final temp:Vector3D = new Vector3D();

	public function new(?points:Array<Vector3D>, closed:Bool = false) {
		if(points != null) for(p in points) this.points.push(p.clone());
		this.closed = closed;
	}

	public function add(x:Float, y:Float, z:Float):FoxSpline {
		points.push(new Vector3D(x, y, z));
		dirty = true;
		return this;
	}

	public function insert(index:Int, x:Float, y:Float, z:Float):FoxSpline {
		points.insert(index, new Vector3D(x, y, z));
		dirty = true;
		return this;
	}

	public function removeAt(index:Int):FoxSpline {
		points.splice(index, 1);
		dirty = true;
		return this;
	}

	public function setPoint(index:Int, x:Float, y:Float, z:Float):FoxSpline {
		if(index >= 0 && index < points.length) {
			points[index].setTo(x, y, z);
			dirty = true;
		}
		return this;
	}

	public function clear():FoxSpline {
		points.resize(0);
		dirty = true;
		return this;
	}

	/**
		Call after changing `points` directly.
	**/
	public inline function invalidate():Void {
		dirty = true;
	}

	public var segmentCount(get, never):Int;

	function get_segmentCount():Int {
		if(points.length < 2) return 0;
		return closed ? points.length : points.length - 1;
	}

	/**
		Position at `t` from 0 to 1, spread by control points instead of distance.
	**/
	public function point(t:Float, ?output:Vector3D):Vector3D {
		output ??= new Vector3D();
		final count = segmentCount;
		if(count == 0) {
			if(points.length == 1) output.copyFrom(points[0]);
			else output.setTo(0, 0, 0);
			return output;
		}
		final s = wrap(t) * count;
		var seg = Math.floor(s);
		if(seg >= count) seg = count - 1;
		evaluate(seg, s - seg, output);
		return output;
	}

	/**
		Position at `t` from 0 to 1 along the length, so equal steps move equal distances.
	**/
	public function pointAt(t:Float, ?output:Vector3D):Vector3D {
		return point(uniformToRaw(t), output);
	}

	/**
		Normalized direction at `t` along the length.
	**/
	public function tangentAt(t:Float, ?output:Vector3D):Vector3D {
		return tangent(uniformToRaw(t), output);
	}

	/**
		Normalized direction at `t` spread by control points.
	**/
	public function tangent(t:Float, ?output:Vector3D):Vector3D {
		output ??= new Vector3D();
		final count = segmentCount;
		if(count == 0) {
			output.setTo(0, 0, -1);
			return output;
		}
		final step = 0.0005;
		var a = closed ? t - step : Math.max(0, t - step);
		var b = closed ? t + step : Math.min(1, t + step);
		point(a, temp);
		point(b, output);
		output.setTo(output.x - temp.x, output.y - temp.y, output.z - temp.z);
		final len = output.length;
		if(len > 0) output.scaleBy(1 / len);
		else output.setTo(0, 0, -1);
		return output;
	}

	/**
		Converts a distance along the curve to `t` for `point`.
	**/
	public function distanceToRaw(distance:Float):Float {
		rebuild();
		final total = lengths.length > 0 ? lengths[lengths.length - 1] : 0;
		if(total <= 0) return 0;
		if(closed) {
			distance %= total;
			if(distance < 0) distance += total;
		}
		else distance = Math.max(0, Math.min(total, distance));
		var lo = 0;
		var hi = lengths.length - 1;
		while(lo < hi) {
			final mid = (lo + hi) >> 1;
			if(lengths[mid] < distance) lo = mid + 1;
			else hi = mid;
		}
		if(lo == 0) return 0;
		final before = lengths[lo - 1];
		final span = lengths[lo] - before;
		final f = span > 0 ? (distance - before) / span : 0;
		return (lo - 1 + f) / (lengths.length - 1);
	}

	public inline function uniformToRaw(t:Float):Float {
		return distanceToRaw(wrap(t) * length);
	}

	/**
		Closest `t` along the length to a point, found by sampling.
	**/
	public function closestT(target:Vector3D, samples:Int = 200):Float {
		var best = 0.0;
		var bestDistance = Math.POSITIVE_INFINITY;
		for(i in 0...samples + 1) {
			final t = i / samples;
			pointAt(t, temp);
			final dx = temp.x - target.x;
			final dy = temp.y - target.y;
			final dz = temp.z - target.z;
			final d = dx * dx + dy * dy + dz * dz;
			if(d < bestDistance) {
				bestDistance = d;
				best = t;
			}
		}
		return best;
	}

	/**
		Evenly spaced points along the curve, for drawing or debugging.
	**/
	public function sample(count:Int):Array<Vector3D> {
		final out:Array<Vector3D> = [];
		if(count < 2) count = 2;
		for(i in 0...count) out.push(pointAt(closed ? i / count : i / (count - 1)));
		return out;
	}

	function wrap(t:Float):Float {
		if(closed) {
			t %= 1;
			if(t < 0) t += 1;
			return t;
		}
		return t < 0 ? 0 : (t > 1 ? 1 : t);
	}

	function control(index:Int):Vector3D {
		final n = points.length;
		if(closed) return points[((index % n) + n) % n];
		if(index < 0) {
			final a = points[0];
			final b = points[1];
			return new Vector3D(a.x * 2 - b.x, a.y * 2 - b.y, a.z * 2 - b.z);
		}
		if(index >= n) {
			final a = points[n - 1];
			final b = points[n - 2];
			return new Vector3D(a.x * 2 - b.x, a.y * 2 - b.y, a.z * 2 - b.z);
		}
		return points[index];
	}

	function evaluate(segment:Int, f:Float, output:Vector3D):Void {
		final p0 = control(segment - 1);
		final p1 = control(segment);
		final p2 = control(segment + 1);
		final p3 = control(segment + 2);

		final t0 = 0.0;
		final t1 = t0 + knot(p0, p1);
		final t2 = t1 + knot(p1, p2);
		final t3 = t2 + knot(p2, p3);
		if(t2 - t1 <= 1e-9) {
			output.copyFrom(p1);
			return;
		}
		final t = t1 + (t2 - t1) * f;

		inline function mix(a:Float, b:Float, ta:Float, tb:Float):Float {
			final span = tb - ta;
			return span <= 1e-9 ? a : (tb - t) / span * a + (t - ta) / span * b;
		}

		inline function axis(a:Float, b:Float, c:Float, d:Float):Float {
			final a1 = mix(a, b, t0, t1);
			final a2 = mix(b, c, t1, t2);
			final a3 = mix(c, d, t2, t3);
			final b1 = mix(a1, a2, t0, t2);
			final b2 = mix(a2, a3, t1, t3);
			return mix(b1, b2, t1, t2);
		}

		output.setTo(axis(p0.x, p1.x, p2.x, p3.x), axis(p0.y, p1.y, p2.y, p3.y), axis(p0.z, p1.z, p2.z, p3.z));
	}

	inline function knot(a:Vector3D, b:Vector3D):Float {
		final dx = b.x - a.x;
		final dy = b.y - a.y;
		final dz = b.z - a.z;
		final d = Math.pow(dx * dx + dy * dy + dz * dz, alpha * 0.5);
		return d < 1e-4 ? 1e-4 : d;
	}

	function rebuild():Void {
		if(!dirty) return;
		dirty = false;
		lengths.resize(0);
		final count = segmentCount;
		if(count == 0) return;
		final steps = count * samplesPerSegment;
		final prev = new Vector3D();
		final cur = new Vector3D();
		var total = 0.0;
		point(0, prev);
		lengths.push(0);
		for(i in 1...steps + 1) {
			point(i / steps, cur);
			total += Vector3D.distance(prev, cur);
			lengths.push(total);
			prev.copyFrom(cur);
		}
	}

	function get_length():Float {
		rebuild();
		return lengths.length > 0 ? lengths[lengths.length - 1] : 0;
	}

	function set_closed(v:Bool):Bool {
		dirty = true;
		return closed = v;
	}

	function set_alpha(v:Float):Float {
		dirty = true;
		return alpha = v;
	}

	function set_samplesPerSegment(v:Int):Int {
		dirty = true;
		return samplesPerSegment = v < 2 ? 2 : v;
	}
}
