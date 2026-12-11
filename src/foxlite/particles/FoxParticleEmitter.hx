package foxlite.particles;

import flixel.util.FlxColor;
import foxlite.FoxCamera;
import foxlite.FoxInstancedModel;
import foxlite.FoxLayer;
import foxlite.instancing.FoxInstanceData;
import foxlite.instancing.FoxInstanceUpdateMode;
import foxlite.material.FoxBlendMode;
import foxlite.material.FoxMaterial;
import foxlite.material.FoxShaderMaterial;
import foxlite.mesh.FoxQuadMesh;
import openfl.geom.Matrix3D;
import openfl.geom.Vector3D;

enum FoxEmitShape {
	POINT;
	SPHERE(radius:Float);
	BOX(width:Float, height:Float, depth:Float);
	RING(radius:Float);
}

class FoxParticleEmitter extends FoxInstancedModel {
	public var maxParticles(default, null):Int;
	public var emitting:Bool = true;
	public var emitRate:Float = 30;
	public var shape:FoxEmitShape = POINT;
	public var lifetimeMin:Float = 1;
	public var lifetimeMax:Float = 2;
	public var speedMin:Float = 1;
	public var speedMax:Float = 2;
	public var direction:Vector3D = new Vector3D(0, 1, 0);
	public var spread:Float = 30;
	public var gravity:Vector3D = new Vector3D(0, 0, 0);
	public var drag:Float = 0;
	public var startSize:Float = 0.2;
	public var endSize:Float = 0;
	public var startColor:FlxColor = FlxColor.WHITE;
	public var endColor:FlxColor = 0x00FFFFFF;
	public var spinMin:Float = 0;
	public var spinMax:Float = 0;
	public var billboard:Bool = true;
	public var worldSpace:Bool = false;
	public var timeScale:Float = 1;
	public var aliveCount(default, null):Int = 0;
	public var onParticleDeath:Null<(x:Float, y:Float, z:Float) -> Void> = null;

	var px:Array<Float> = [];
	var py:Array<Float> = [];
	var pz:Array<Float> = [];
	var vx:Array<Float> = [];
	var vy:Array<Float> = [];
	var vz:Array<Float> = [];
	var age:Array<Float> = [];
	var life:Array<Float> = [];
	var spin:Array<Float> = [];
	var angle:Array<Float> = [];
	var sizeJitter:Array<Float> = [];
	var emitAccumulator:Float = 0;

	final matrix:Matrix3D = new Matrix3D();
	final facing:Matrix3D = new Matrix3D();
	final inverseModel:Matrix3D = new Matrix3D();
	final rotationInverse:Matrix3D = new Matrix3D();
	final colorVector:Vector3D = new Vector3D();
	final zAxis:Vector3D = new Vector3D(0, 0, 1);
	final origin:Vector3D = new Vector3D(0, 0, 0, 1);

	public function new(maxParticles:Int = 256, ?material:FoxMaterial, x:Float = 0, y:Float = 0, z:Float = 0, layers:FoxLayer = 0x1, ?groups:Array<Int>) {
		super(0, x, y, z, layers, groups, false);
		this.maxParticles = maxParticles < 1 ? 1 : maxParticles;
		instanceData = new FoxInstanceData();
		instanceCount = this.maxParticles;
		instanceCount = 0;
		updateMode = FoxInstanceUpdateMode.ALL;
		if(material == null) material = softMaterial();
		meshes = [new FoxQuadMesh(1, 1, material)];
	}

	public static function softMaterial(additive:Bool = true, hardness:Float = 0):FoxMaterial {
		final material = FoxShaderMaterial.create('
uniform float uHardness;
void main(void) {
	float d = length(foxlite_TexCoordv - 0.5) * 2.0;
	float a = 1.0 - smoothstep(uHardness * 0.95, 1.0, d);
	a *= a;
	vec4 c = foxlite_Colorv;
	gl_FragColor = vec4(c.rgb * c.a * a, c.a * a);
}');
		material.setParam("uHardness", hardness);
		material.blendMode = additive ? FoxBlendMode.ADD : FoxBlendMode.PREMULTIPLIED_ALPHA;
		material.depthWrite = false;
		return material;
	}

	public function burst(count:Int):Int {
		var spawned = 0;
		for(_ in 0...count) {
			if(aliveCount >= maxParticles) break;
			spawn();
			spawned++;
		}
		return spawned;
	}

	public function clear():Void {
		aliveCount = 0;
		instanceCount = 0;
		emitAccumulator = 0;
	}

	public function setColors(start:FlxColor, end:FlxColor):FoxParticleEmitter {
		startColor = start;
		endColor = end;
		return this;
	}

	public function setSizes(start:Float, end:Float):FoxParticleEmitter {
		startSize = start;
		endSize = end;
		return this;
	}

	public function setLifetime(min:Float, max:Float):FoxParticleEmitter {
		lifetimeMin = min;
		lifetimeMax = max;
		return this;
	}

	public function setSpeed(min:Float, max:Float):FoxParticleEmitter {
		speedMin = min;
		speedMax = max;
		return this;
	}

	public override function update(dt:Float) {
		super.update(dt);
		final step = dt * timeScale;
		if(step <= 0) return;

		if(emitting && emitRate > 0) {
			emitAccumulator += step * emitRate;
			while(emitAccumulator >= 1 && aliveCount < maxParticles) {
				spawn();
				emitAccumulator -= 1;
			}
			if(aliveCount >= maxParticles) emitAccumulator = 0;
		}

		final dragFactor = drag > 0 ? Math.exp(-drag * step) : 1;
		var i = 0;
		while(i < aliveCount) {
			age[i] += step;
			if(age[i] >= life[i]) {
				if(onParticleDeath != null) onParticleDeath(px[i], py[i], pz[i]);
				kill(i);
				continue;
			}
			vx[i] = (vx[i] + gravity.x * step) * dragFactor;
			vy[i] = (vy[i] + gravity.y * step) * dragFactor;
			vz[i] = (vz[i] + gravity.z * step) * dragFactor;
			px[i] += vx[i] * step;
			py[i] += vy[i] * step;
			pz[i] += vz[i] * step;
			angle[i] += spin[i] * step;
			i++;
		}
	}

	public override function draw(camera:FoxCamera) {
		instanceCount = aliveCount;
		if(aliveCount > 0) {
			buildFacing(camera);
			for(i in 0...aliveCount) {
				final t = age[i] / life[i];
				final size = (startSize + (endSize - startSize) * t) * sizeJitter[i];
				matrix.identity();
				matrix.appendScale(size, size, size);
				if(angle[i] != 0) matrix.appendRotation(angle[i], zAxis);
				if(billboard) matrix.append(facing);
				if(worldSpace) {
					matrix.appendTranslation(px[i], py[i], pz[i]);
					matrix.append(inverseModel);
				} else
					matrix.appendTranslation(px[i], py[i], pz[i]);
				instanceData.setInstanceTransform(i, matrix);
				final c = FlxColor.interpolate(startColor, endColor, t);
				colorVector.setTo(c.redFloat, c.greenFloat, c.blueFloat);
				colorVector.w = c.alphaFloat;
				instanceData.setInstanceColor(i, colorVector);
			}
			__instanceBufferDirty = true;
		}
		if(aliveCount > 0) super.draw(camera);
	}

	function buildFacing(camera:FoxCamera):Void {
		inverseModel.copyFrom(transform);
		inverseModel.invert();
		if(!billboard || camera == null) return;
		facing.copyFrom(camera.viewMatrix);
		facing.copyColumnFrom(3, origin);
		facing.transpose();
		if(!worldSpace) {
			rotationInverse.copyFrom(transform);
			rotationInverse.copyColumnFrom(3, origin);
			rotationInverse.invert();
			facing.append(rotationInverse);
		}
	}

	function spawn():Void {
		final i = aliveCount++;
		var sx = 0.0, sy = 0.0, sz = 0.0;
		switch(shape) {
			case POINT:
			case SPHERE(radius):
				final u = Math.random() * 2 - 1;
				final th = Math.random() * Math.PI * 2;
				final rr = radius * Math.pow(Math.random(), 1 / 3);
				final s = Math.sqrt(1 - u * u);
				sx = Math.cos(th) * s * rr;
				sy = u * rr;
				sz = Math.sin(th) * s * rr;
			case BOX(w, h, d):
				sx = (Math.random() - 0.5) * w;
				sy = (Math.random() - 0.5) * h;
				sz = (Math.random() - 0.5) * d;
			case RING(radius):
				final th = Math.random() * Math.PI * 2;
				sx = Math.cos(th) * radius;
				sz = Math.sin(th) * radius;
		}

		var dx = direction.x, dy = direction.y, dz = direction.z;
		final len = Math.sqrt(dx * dx + dy * dy + dz * dz);
		if(len > 0) {
			dx /= len;
			dy /= len;
			dz /= len;
		} else
			dy = 1;
		if(spread > 0) {
			final cone = Math.cos(Math.min(180, spread) * Math.PI / 180);
			final ct = 1 - Math.random() * (1 - cone);
			final st = Math.sqrt(Math.max(0, 1 - ct * ct));
			final phi = Math.random() * Math.PI * 2;
			var ax = Math.abs(dx) < 0.9 ? 1.0 : 0.0;
			var ay = Math.abs(dx) < 0.9 ? 0.0 : 1.0;
			var tx = dy * 0 - dz * ay;
			var ty = dz * ax - dx * 0;
			var tz = dx * ay - dy * ax;
			final tl = Math.sqrt(tx * tx + ty * ty + tz * tz);
			tx /= tl;
			ty /= tl;
			tz /= tl;
			final bx = dy * tz - dz * ty;
			final by = dz * tx - dx * tz;
			final bz = dx * ty - dy * tx;
			final cp = Math.cos(phi) * st;
			final sp = Math.sin(phi) * st;
			final nx = dx * ct + tx * cp + bx * sp;
			final ny = dy * ct + ty * cp + by * sp;
			final nz = dz * ct + tz * cp + bz * sp;
			dx = nx;
			dy = ny;
			dz = nz;
		}

		final speed = speedMin + Math.random() * (speedMax - speedMin);
		if(worldSpace) {
			final g = globalPosition;
			sx += g.x;
			sy += g.y;
			sz += g.z;
		}
		px[i] = sx;
		py[i] = sy;
		pz[i] = sz;
		vx[i] = dx * speed;
		vy[i] = dy * speed;
		vz[i] = dz * speed;
		age[i] = 0;
		life[i] = Math.max(0.001, lifetimeMin + Math.random() * (lifetimeMax - lifetimeMin));
		spin[i] = spinMin + Math.random() * (spinMax - spinMin);
		angle[i] = Math.random() * 360 * (spinMax != 0 || spinMin != 0 ? 1 : 0);
		sizeJitter[i] = 0.8 + Math.random() * 0.4;
	}

	function kill(i:Int):Void {
		final last = --aliveCount;
		if(i == last) return;
		px[i] = px[last];
		py[i] = py[last];
		pz[i] = pz[last];
		vx[i] = vx[last];
		vy[i] = vy[last];
		vz[i] = vz[last];
		age[i] = age[last];
		life[i] = life[last];
		spin[i] = spin[last];
		angle[i] = angle[last];
		sizeJitter[i] = sizeJitter[last];
	}
}
