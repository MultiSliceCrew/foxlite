package foxlite.extras;

import flixel.FlxBasic;
import flixel.group.FlxGroup.FlxTypedGroup;
import foxlite.FoxCamera;
import foxlite.FoxObject;
import openfl.geom.Vector3D;

/**
	A small per-frame action attached to a `FoxObject`. Add behaviors to a `FoxBehaviors` group.
**/
class FoxBehavior extends FlxBasic {
	public var target:FoxObject;
	public var time(default, null):Float = 0;

	public function new(target:FoxObject) {
		super();
		this.target = target;
	}

	public override function update(elapsed:Float) {
		super.update(elapsed);
		if(target == null) return;
		time += elapsed;
		step(elapsed);
	}

	function step(elapsed:Float):Void {}

	public override function destroy() {
		target = null;
		super.destroy();
	}
}

/**
	Spins an object at a fixed speed in radians per second.
**/
class FoxSpin extends FoxBehavior {
	public var speed:Vector3D;

	public function new(target:FoxObject, x:Float = 0, y:Float = 1, z:Float = 0) {
		super(target);
		speed = new Vector3D(x, y, z);
	}

	override function step(elapsed:Float):Void {
		target.rotation.x += speed.x * elapsed;
		target.rotation.y += speed.y * elapsed;
		target.rotation.z += speed.z * elapsed;
	}
}

/**
	Floats an object up and down around where it started.
**/
class FoxBob extends FoxBehavior {
	public var amplitude:Vector3D;
	public var frequency:Float;
	public var phase:Float;
	final base:Vector3D;

	public function new(target:FoxObject, height:Float = 0.25, frequency:Float = 1, phase:Float = 0) {
		super(target);
		amplitude = new Vector3D(0, height, 0);
		this.frequency = frequency;
		this.phase = phase;
		base = target.position.clone();
	}

	public function rebase():Void {
		if(target != null) base.copyFrom(target.position);
	}

	override function step(elapsed:Float):Void {
		final w = Math.sin((time * frequency + phase) * Math.PI * 2);
		target.setPosition(base.x + amplitude.x * w, base.y + amplitude.y * w, base.z + amplitude.z * w);
	}

	public override function destroy() {
		if(target != null) target.setPosition(base.x, base.y, base.z);
		super.destroy();
	}
}

/**
	Keeps an object turned toward a camera, like a sprite in 3D.
**/
class FoxBillboard extends FoxBehavior {
	public var foxCamera:FoxCamera;

	/**
		Only turns around the Y axis so the object stays upright.
	**/
	public var lockY:Bool = true;

	public var cameraFacing:Bool = false;

	final dir:Vector3D = new Vector3D();

	public function new(target:FoxObject, camera:FoxCamera, lockY:Bool = true) {
		super(target);
		this.foxCamera = camera;
		this.lockY = lockY;
	}

	override function step(elapsed:Float):Void {
		if(foxCamera == null) return;
		final c = foxCamera.globalPosition;
		final p = target.globalPosition;
		dir.setTo(c.x - p.x, lockY ? 0 : c.y - p.y, c.z - p.z);
		FoxPathFollower.face(target, dir, cameraFacing);
	}

	public override function destroy() {
		foxCamera = null;
		super.destroy();
	}
}

/**
	Smoothly moves an object toward another one, keeping an offset.
**/
class FoxFollow extends FoxBehavior {
	public var leader:FoxObject;
	public var offset:Vector3D;

	/**
		How quickly it catches up, 1 snaps right away.
	**/
	public var lerp:Float = 0.1;

	public var lookAtLeader:Bool = false;
	public var cameraFacing:Bool = true;

	/**
		Stops moving when this close.
	**/
	public var deadZone:Float = 0;

	final dir:Vector3D = new Vector3D();

	public function new(target:FoxObject, leader:FoxObject, ?offset:Vector3D, lerp:Float = 0.1) {
		super(target);
		this.leader = leader;
		this.offset = offset ?? new Vector3D();
		this.lerp = lerp;
	}

	override function step(elapsed:Float):Void {
		if(leader == null) return;
		final l = leader.position;
		final gx = l.x + offset.x;
		final gy = l.y + offset.y;
		final gz = l.z + offset.z;
		final p = target.position;
		dir.setTo(gx - p.x, gy - p.y, gz - p.z);
		if(dir.length > deadZone) {
			final f = lerp >= 1 ? 1 : 1 - Math.pow(1 - Math.max(0, lerp), elapsed * 60);
			target.setPosition(p.x + dir.x * f, p.y + dir.y * f, p.z + dir.z * f);
		}
		if(lookAtLeader) FoxPathFollower.lookAt(target, l.x, l.y, l.z, cameraFacing);
	}

	public override function destroy() {
		leader = null;
		super.destroy();
	}
}

/**
	Scales an object in and out like a heartbeat.
**/
class FoxPulse extends FoxBehavior {
	public var amount:Float;
	public var frequency:Float;
	final base:Vector3D;

	public function new(target:FoxObject, amount:Float = 0.1, frequency:Float = 1) {
		super(target);
		this.amount = amount;
		this.frequency = frequency;
		base = target.scale.clone();
	}

	override function step(elapsed:Float):Void {
		final f = 1 + Math.sin(time * frequency * Math.PI * 2) * amount;
		target.setScale(base.x * f, base.y * f, base.z * f);
	}

	public override function destroy() {
		if(target != null) target.setScale(base.x, base.y, base.z);
		super.destroy();
	}
}

/**
	Shakes an object with a trauma value that fades over time. Works on cameras too.
**/
class FoxShake extends FoxBehavior {
	public var trauma:Float = 0;
	public var decay:Float = 1.5;
	public var maxOffset:Vector3D;
	public var maxRotation:Vector3D;
	public var frequency:Float = 18;
	final offset:Vector3D = new Vector3D();
	final turn:Vector3D = new Vector3D();
	final seed:Float;

	public function new(target:FoxObject, offset:Float = 0.15, rotation:Float = 0.03, decay:Float = 1.5) {
		super(target);
		maxOffset = new Vector3D(offset, offset, offset * 0.5);
		maxRotation = new Vector3D(rotation, rotation, rotation);
		this.decay = decay;
		seed = Math.random() * 1000;
	}

	public function add(amount:Float):FoxShake {
		trauma = Math.min(1, trauma + amount);
		return this;
	}

	inline function wave(channel:Float):Float {
		final t = (time + seed) * frequency + channel * 13.37;
		return (Math.sin(t) + Math.sin(t * 2.131 + 1.7) * 0.5 + Math.sin(t * 4.417 + 0.3) * 0.25) / 1.75;
	}

	override function step(elapsed:Float):Void {
		final p = target.position;
		final r = target.rotation;
		final px = p.x - offset.x;
		final py = p.y - offset.y;
		final pz = p.z - offset.z;
		r.x -= turn.x;
		r.y -= turn.y;
		r.z -= turn.z;
		trauma = Math.max(0, trauma - decay * elapsed);
		final power = trauma * trauma;
		offset.setTo(maxOffset.x * power * wave(0), maxOffset.y * power * wave(1), maxOffset.z * power * wave(2));
		turn.setTo(maxRotation.x * power * wave(3), maxRotation.y * power * wave(4), maxRotation.z * power * wave(5));
		r.x += turn.x;
		r.y += turn.y;
		r.z += turn.z;
		target.setPosition(px + offset.x, py + offset.y, pz + offset.z);
	}

	public override function destroy() {
		if(target != null) {
			final p = target.position;
			target.setPosition(p.x - offset.x, p.y - offset.y, p.z - offset.z);
			target.rotation.x -= turn.x;
			target.rotation.y -= turn.y;
			target.rotation.z -= turn.z;
		}
		super.destroy();
	}
}

/**
	Moves an object in a circle around a point or another object.
**/
class FoxOrbit extends FoxBehavior {
	public var center:Vector3D;
	public var leader:FoxObject;
	public var radius:Float;
	public var speed:Float;
	public var height:Float;
	public var tilt:Float = 0;
	public var angle:Float;
	public var faceCenter:Bool = false;
	public var cameraFacing:Bool = false;

	public function new(target:FoxObject, ?center:Vector3D, radius:Float = 2, speed:Float = 1, height:Float = 0, startAngle:Float = 0) {
		super(target);
		this.center = center ?? new Vector3D();
		this.radius = radius;
		this.speed = speed;
		this.height = height;
		angle = startAngle;
	}

	override function step(elapsed:Float):Void {
		angle += speed * elapsed;
		final c = leader != null ? leader.position : center;
		final x = Math.cos(angle) * radius;
		final z = Math.sin(angle) * radius;
		final y = height + Math.sin(angle) * Math.sin(tilt) * radius;
		target.setPosition(c.x + x, c.y + y, c.z + z * Math.cos(tilt));
		if(faceCenter) FoxPathFollower.lookAt(target, c.x, c.y, c.z, cameraFacing);
	}

	public override function destroy() {
		leader = null;
		super.destroy();
	}
}

/**
	Keeps an object turned toward a point or another object.
**/
class FoxLookAt extends FoxBehavior {
	public var point:Vector3D;
	public var leader:FoxObject;
	public var cameraFacing:Bool = true;

	public function new(target:FoxObject, ?leader:FoxObject, ?point:Vector3D) {
		super(target);
		this.leader = leader;
		this.point = point ?? new Vector3D();
	}

	override function step(elapsed:Float):Void {
		final p = leader != null ? leader.globalPosition : point;
		FoxPathFollower.lookAt(target, p.x, p.y, p.z, cameraFacing);
	}

	public override function destroy() {
		leader = null;
		super.destroy();
	}
}

/**
	A group that updates behaviors and drops ones whose target was destroyed.
**/
class FoxBehaviors extends FlxTypedGroup<FoxBehavior> {
	public function shake(target:FoxObject, trauma:Float = 0.6, offset:Float = 0.15, rotation:Float = 0.03, decay:Float = 1.5):FoxShake {
		for(b in members) if(b != null && b.target == target && (b is FoxShake)) return (cast b : FoxShake).add(trauma);
		final shake:FoxShake = cast add(new FoxShake(target, offset, rotation, decay));
		return shake.add(trauma);
	}

	public function orbit(target:FoxObject, ?center:Vector3D, radius:Float = 2, speed:Float = 1, height:Float = 0, startAngle:Float = 0):FoxOrbit {
		return cast add(new FoxOrbit(target, center, radius, speed, height, startAngle));
	}

	public function lookAt(target:FoxObject, ?leader:FoxObject, ?point:Vector3D):FoxLookAt {
		return cast add(new FoxLookAt(target, leader, point));
	}
	public function spin(target:FoxObject, x:Float = 0, y:Float = 1, z:Float = 0):FoxSpin {
		return cast add(new FoxSpin(target, x, y, z));
	}

	public function bob(target:FoxObject, height:Float = 0.25, frequency:Float = 1, phase:Float = 0):FoxBob {
		return cast add(new FoxBob(target, height, frequency, phase));
	}

	public function billboard(target:FoxObject, camera:FoxCamera, lockY:Bool = true):FoxBillboard {
		return cast add(new FoxBillboard(target, camera, lockY));
	}

	public function follow(target:FoxObject, leader:FoxObject, ?offset:Vector3D, lerp:Float = 0.1):FoxFollow {
		return cast add(new FoxFollow(target, leader, offset, lerp));
	}

	public function pulse(target:FoxObject, amount:Float = 0.1, frequency:Float = 1):FoxPulse {
		return cast add(new FoxPulse(target, amount, frequency));
	}

	/**
		Removes and destroys every behavior on an object.
	**/
	public function clearFor(target:FoxObject):Void {
		for(b in members.copy()) if(b != null && b.target == target) {
			remove(b, true);
			b.destroy();
		}
	}

	public override function update(elapsed:Float) {
		for(b in members.copy()) if(b != null && (b.target == null || isGone(b.target))) {
			remove(b, true);
			b.destroy();
		}
		super.update(elapsed);
	}

	static function isGone(object:FoxObject):Bool {
		return object.__destroyed;
	}
}
