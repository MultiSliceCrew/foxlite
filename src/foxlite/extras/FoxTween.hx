package foxlite.extras;

import flixel.tweens.FlxEase.EaseFunction;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import foxlite.FoxObject;
import foxlite.material.FoxMaterial;
import openfl.geom.Vector3D;

typedef FoxTweenOptions = {
	?ease:EaseFunction,
	?startDelay:Float,
	?onComplete:FlxTween->Void,
	?onUpdate:FlxTween->Void,
	?type:FlxTweenType,
	?loopDelay:Float
}

class FoxTween {
	public static function move(target:FoxObject, x:Float, y:Float, z:Float, duration:Float, ?options:FoxTweenOptions):FlxTween {
		return vector(target.position, x, y, z, duration, options);
	}

	public static function moveBy(target:FoxObject, dx:Float, dy:Float, dz:Float, duration:Float, ?options:FoxTweenOptions):FlxTween {
		return vector(target.position, target.position.x + dx, target.position.y + dy, target.position.z + dz, duration, options);
	}

	public static function rotate(target:FoxObject, x:Float, y:Float, z:Float, duration:Float, ?options:FoxTweenOptions):FlxTween {
		final from = target.getAngle();
		return FlxTween.num(0, 1, duration, toFlx(options), t -> target.setAngle(from.x + (x - from.x) * t, from.y + (y - from.y) * t, from.z + (z - from.z) * t));
	}

	public static function rotateBy(target:FoxObject, dx:Float, dy:Float, dz:Float, duration:Float, ?options:FoxTweenOptions):FlxTween {
		final from = target.getAngle();
		return rotate(target, from.x + dx, from.y + dy, from.z + dz, duration, options);
	}

	public static function scale(target:FoxObject, x:Float, y:Float, z:Float, duration:Float, ?options:FoxTweenOptions):FlxTween {
		final fx = target.scale.x, fy = target.scale.y, fz = target.scale.z;
		return FlxTween.num(0, 1, duration, toFlx(options), t -> target.setScale(fx + (x - fx) * t, fy + (y - fy) * t, fz + (z - fz) * t));
	}

	public static function uniformScale(target:FoxObject, value:Float, duration:Float, ?options:FoxTweenOptions):FlxTween {
		return scale(target, value, value, value, duration, options);
	}

	public static function arc(target:FoxObject, x:Float, y:Float, z:Float, height:Float, duration:Float, ?options:FoxTweenOptions):FlxTween {
		final fx = target.x, fy = target.y, fz = target.z;
		return FlxTween.num(0, 1, duration, toFlx(options), t -> target.setPosition(fx + (x - fx) * t, fy + (y - fy) * t + Math.sin(t * Math.PI) * height, fz + (z - fz) * t));
	}

	public static function path(target:FoxObject, points:Array<Vector3D>, duration:Float, ?options:FoxTweenOptions):FlxTween {
		if(points.length == 0) return FlxTween.num(0, 1, duration, toFlx(options));
		final lengths:Array<Float> = [0];
		var total = 0.0;
		for(i in 1...points.length) {
			total += Vector3D.distance(points[i - 1], points[i]);
			lengths.push(total);
		}
		return FlxTween.num(0, 1, duration, toFlx(options), t -> {
			if(points.length == 1 || total <= 0) {
				target.setPosition(points[0].x, points[0].y, points[0].z);
				return;
			}
			final d = t * total;
			var i = 1;
			while(i < lengths.length - 1 && lengths[i] < d) i++;
			final seg = lengths[i] - lengths[i - 1];
			final k = seg > 0 ? (d - lengths[i - 1]) / seg : 0;
			final a = points[i - 1], b = points[i];
			target.setPosition(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k, a.z + (b.z - a.z) * k);
		});
	}

	public static function color(material:FoxMaterial, to:FlxColor, duration:Float, ?options:FoxTweenOptions):FlxTween {
		final raw:Dynamic = material.getParam("color");
		final current:Array<Float> = raw != null ? cast raw : [1.0, 1.0, 1.0, 1.0];
		final from = FlxColor.fromRGBFloat(current[0], current[1], current[2], current.length > 3 ? current[3] : 1);
		return FlxTween.num(0, 1, duration, toFlx(options), t -> {
			final c = FlxColor.interpolate(from, to, t);
			material.setParam("color", [c.redFloat, c.greenFloat, c.blueFloat, c.alphaFloat]);
		});
	}

	public static function param(material:FoxMaterial, name:String, to:Float, duration:Float, ?options:FoxTweenOptions):FlxTween {
		final value:Dynamic = material.getParam(name);
		final from:Float = value == null ? 0 : (Std.isOfType(value, Array) ? (value : Array<Float>)[0] : value);
		return FlxTween.num(from, to, duration, toFlx(options), v -> material.setParam(name, v));
	}

	public static function punchScale(target:FoxObject, amount:Float = 0.2, duration:Float = 0.35):FlxTween {
		final bx = target.scale.x, by = target.scale.y, bz = target.scale.z;
		return FlxTween.num(0, 1, duration, null, t -> {
			final k = 1 + amount * Math.sin(t * Math.PI * 3) * (1 - t);
			target.setScale(bx * k, by * k, bz * k);
		});
	}

	public static function cancelOf(target:Dynamic):Void {
		FlxTween.cancelTweensOf(target);
	}

	static function vector(v:Vector3D, x:Float, y:Float, z:Float, duration:Float, ?options:FoxTweenOptions):FlxTween {
		final fx = v.x, fy = v.y, fz = v.z;
		return FlxTween.num(0, 1, duration, toFlx(options), t -> v.setTo(fx + (x - fx) * t, fy + (y - fy) * t, fz + (z - fz) * t));
	}

	static function toFlx(?options:FoxTweenOptions):TweenOptions {
		if(options == null) return null;
		return {
			ease: options.ease,
			startDelay: options.startDelay,
			onComplete: options.onComplete,
			onUpdate: options.onUpdate,
			type: options.type,
			loopDelay: options.loopDelay
		};
	}
}
