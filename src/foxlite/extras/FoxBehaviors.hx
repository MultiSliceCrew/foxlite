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
	A group that updates behaviors and drops ones whose target was destroyed.
**/
class FoxBehaviors extends FlxTypedGroup<FoxBehavior> {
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
