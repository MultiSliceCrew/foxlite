package foxlite.extras;

import flixel.FlxBasic;
import flixel.util.FlxSignal;
import foxlite.FoxObject;
import foxlite.math.FoxSpline;
import openfl.geom.Vector3D;

enum FoxPathMode {
	ONCE;
	LOOP;
	PINGPONG;
}

/**
	Moves a `FoxObject` along a `FoxSpline` at a steady speed, for camera paths and moving props.
**/
class FoxPathFollower extends FlxBasic {
	public var target:FoxObject;
	public var spline:FoxSpline;

	/**
		Units per second along the curve.
	**/
	public var speed:Float = 1;

	public var mode:FoxPathMode = ONCE;

	/**
		Turns the target to face where it is going.
	**/
	public var orient:Bool = true;

	/**
		Distance ahead used for facing.
	**/
	public var lookAhead:Float = 0.25;

	/**
		Point to keep facing instead of the path direction, when set.
	**/
	public var lookTarget:Null<Vector3D>;

	/**
		How fast rotation catches up, 0 for instant.
	**/
	public var turnSmoothing:Float = 0;

	/**
		Use camera angles, where yaw 0 looks down -Z. Turn off for models that face +Z.
	**/
	public var cameraFacing:Bool = true;

	public var offset:Vector3D = new Vector3D();

	public var distance(default, set):Float = 0;
	public var progress(get, set):Float;
	public var playing(default, null):Bool = false;
	public var direction(default, null):Int = 1;

	public final onComplete:FlxSignal = new FlxSignal();
	public final onLoop:FlxSignal = new FlxSignal();

	final pos:Vector3D = new Vector3D();
	final ahead:Vector3D = new Vector3D();

	public function new(target:FoxObject, spline:FoxSpline, speed:Float = 1) {
		super();
		this.target = target;
		this.spline = spline;
		this.speed = speed;
	}

	public function play(fromStart:Bool = true):FoxPathFollower {
		if(fromStart) {
			direction = 1;
			distance = 0;
		}
		playing = true;
		apply(0);
		return this;
	}

	public function pause():FoxPathFollower {
		playing = false;
		return this;
	}

	public function resume():FoxPathFollower {
		playing = true;
		return this;
	}

	public function stop():FoxPathFollower {
		playing = false;
		direction = 1;
		distance = 0;
		apply(0);
		return this;
	}

	/**
		Places the target at a fraction of the path without playing.
	**/
	public function seek(t:Float):FoxPathFollower {
		progress = t;
		apply(0);
		return this;
	}

	public override function update(elapsed:Float) {
		super.update(elapsed);
		if(!playing || spline == null || target == null) return;
		final total = spline.length;
		if(total <= 0) return;

		var next = distance + speed * elapsed * direction;
		switch(mode) {
			case ONCE:
				if(next >= total || next <= 0) {
					distance = next >= total ? total : 0;
					playing = false;
					apply(elapsed);
					onComplete.dispatch();
					return;
				}
			case LOOP:
				if(next >= total || next < 0) {
					next = ((next % total) + total) % total;
					onLoop.dispatch();
				}
			case PINGPONG:
				if(next >= total) {
					next = total - (next - total);
					direction = -1;
					onLoop.dispatch();
				}
				else if(next <= 0) {
					next = -next;
					direction = 1;
					onLoop.dispatch();
				}
		}
		distance = next;
		apply(elapsed);
	}

	function apply(elapsed:Float):Void {
		if(spline == null || target == null) return;
		spline.point(spline.distanceToRaw(distance), pos);
		target.setPosition(pos.x + offset.x, pos.y + offset.y, pos.z + offset.z);
		if(!orient) return;

		if(lookTarget != null) ahead.setTo(lookTarget.x - pos.x - offset.x, lookTarget.y - pos.y - offset.y, lookTarget.z - pos.z - offset.z);
		else {
			final total = spline.length;
			var d = distance + lookAhead * direction;
			if(mode == LOOP) d = ((d % total) + total) % total;
			else d = Math.max(0, Math.min(total, d));
			spline.point(spline.distanceToRaw(d), ahead);
			ahead.setTo(ahead.x - pos.x, ahead.y - pos.y, ahead.z - pos.z);
			if(ahead.lengthSquared < 1e-10) spline.tangentAt(total > 0 ? distance / total : 0, ahead);
		}
		face(target, ahead, cameraFacing, turnSmoothing > 0 && elapsed > 0 ? Math.min(1, elapsed * 60 / turnSmoothing) : 1);
	}

	/**
		Turns an object to face along a direction. `amount` below 1 blends toward it.
	**/
	public static function face(object:FoxObject, dir:Vector3D, cameraFacing:Bool = true, amount:Float = 1):Void {
		final horizontal = Math.sqrt(dir.x * dir.x + dir.z * dir.z);
		if(horizontal < 1e-9 && Math.abs(dir.y) < 1e-9) return;
		final yaw = cameraFacing ? Math.atan2(-dir.x, -dir.z) : Math.atan2(dir.x, dir.z);
		final pitch = cameraFacing ? Math.atan2(dir.y, horizontal) : -Math.atan2(dir.y, horizontal);
		if(amount >= 1) {
			object.rotation.x = pitch;
			object.rotation.y = yaw;
			return;
		}
		object.rotation.x += (pitch - object.rotation.x) * amount;
		var dy = yaw - object.rotation.y;
		while(dy > Math.PI) dy -= Math.PI * 2;
		while(dy < -Math.PI) dy += Math.PI * 2;
		object.rotation.y += dy * amount;
	}

	/**
		Turns an object to face a world point.
	**/
	public static function lookAt(object:FoxObject, x:Float, y:Float, z:Float, cameraFacing:Bool = true):Void {
		final p = object.position;
		face(object, new Vector3D(x - p.x, y - p.y, z - p.z), cameraFacing);
	}

	function set_distance(v:Float):Float {
		return distance = v;
	}

	function get_progress():Float {
		final total = spline == null ? 0 : spline.length;
		return total > 0 ? distance / total : 0;
	}

	function set_progress(v:Float):Float {
		final total = spline == null ? 0 : spline.length;
		distance = Math.max(0, Math.min(1, v)) * total;
		return v;
	}

	public override function destroy() {
		onComplete.removeAll();
		onLoop.removeAll();
		target = null;
		spline = null;
		lookTarget = null;
		super.destroy();
	}
}
