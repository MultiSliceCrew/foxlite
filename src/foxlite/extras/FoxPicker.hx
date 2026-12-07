package foxlite.extras;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.math.FlxPoint;
import flixel.util.FlxSignal.FlxTypedSignal;
import foxlite.FoxCamera;
import foxlite.FoxLayer;
import foxlite.FoxModel;
import foxlite.FoxScene;
import foxlite.math.FoxRay;

/**
	Finds the 3D model under the mouse or a touch and sends hover, press, release and click signals.
	Add it to a state after the scene so it updates every frame.
**/
class FoxPicker extends FlxBasic {
	public var scene:FoxScene;

	/**
		Camera used to make rays, the first scene camera when null.
	**/
	public var foxCamera:FoxCamera;

	/**
		Flixel camera the scene is drawn on, the scene's camera when null.
	**/
	public var viewCamera:FlxCamera;

	public var layers:Null<FoxLayer>;
	public var filter:FoxModel->Bool;

	/**
		Largest pointer movement in pixels between press and release that still counts as a click.
	**/
	public var clickSlop:Float = 12;

	public var hovered(default, null):Null<FoxModel>;
	public var pressedModel(default, null):Null<FoxModel>;
	public var lastHit(default, null):Null<FoxRayHit>;

	public final onOver:FlxTypedSignal<FoxModel->Void> = new FlxTypedSignal();
	public final onOut:FlxTypedSignal<FoxModel->Void> = new FlxTypedSignal();
	public final onPress:FlxTypedSignal<FoxModel->FoxRayHit->Void> = new FlxTypedSignal();
	public final onRelease:FlxTypedSignal<FoxModel->Void> = new FlxTypedSignal();
	public final onClick:FlxTypedSignal<FoxModel->FoxRayHit->Void> = new FlxTypedSignal();

	final ray:FoxRay = new FoxRay();
	final point:FlxPoint = FlxPoint.get();
	var pressX:Float = 0;
	var pressY:Float = 0;
	var pressHit:Null<FoxRayHit>;

	public function new(scene:FoxScene, ?foxCamera:FoxCamera) {
		super();
		this.scene = scene;
		this.foxCamera = foxCamera;
	}

	/**
		Finds the closest model at a position in game space, or null.
	**/
	public function pickAt(gameX:Float, gameY:Float):Null<FoxRayHit> {
		final r = rayAt(gameX, gameY);
		return r == null ? null : scene.raycast(r, layers, filter);
	}

	/**
		All models at a position in game space, closest first.
	**/
	public function pickAllAt(gameX:Float, gameY:Float):Array<FoxRayHit> {
		final r = rayAt(gameX, gameY);
		return r == null ? [] : scene.raycastAll(r, layers, filter);
	}

	/**
		The world space ray through a position in game space, or null when it misses the scene.
	**/
	public function rayAt(gameX:Float, gameY:Float, ?output:FoxRay):Null<FoxRay> {
		final cam = activeCamera();
		if(cam == null || scene == null || scene.__width <= 0 || scene.__height <= 0) return null;
		if(!toScene(gameX, gameY, point)) return null;
		return cam.screenRay(point.x, point.y, scene.__width, scene.__height, output ?? ray);
	}

	/**
		Converts a game position to a pixel of the scene render, false when outside it.
	**/
	public function toScene(gameX:Float, gameY:Float, output:FlxPoint):Bool {
		final view = viewCamera ?? scene.camera ?? FlxG.camera;
		final sx = scene.x - scene.offset.x - view.scroll.x * scene.scrollFactor.x;
		final sy = scene.y - scene.offset.y - view.scroll.y * scene.scrollFactor.y;
		var lx = gameX + view.scroll.x - sx - scene.origin.x;
		var ly = gameY + view.scroll.y - sy - scene.origin.y;
		if(scene.angle != 0) {
			final rad = -scene.angle * Math.PI / 180;
			final cos = Math.cos(rad);
			final sin = Math.sin(rad);
			final rx = lx * cos - ly * sin;
			final ry = lx * sin + ly * cos;
			lx = rx;
			ly = ry;
		}
		lx = lx / (scene.scale.x == 0 ? 1 : scene.scale.x) + scene.origin.x;
		ly = ly / (scene.scale.y == 0 ? 1 : scene.scale.y) + scene.origin.y;
		final fw = scene.frameWidth > 0 ? scene.frameWidth : scene.__width;
		final fh = scene.frameHeight > 0 ? scene.frameHeight : scene.__height;
		if(scene.flipX) lx = fw - lx;
		if(scene.flipY) ly = fh - ly;
		output.set(lx / fw * scene.__width, ly / fh * scene.__height);
		return lx >= 0 && ly >= 0 && lx < fw && ly < fh;
	}

	public override function update(elapsed:Float) {
		super.update(elapsed);
		if(scene == null || !scene.exists) return;

		var px:Float = 0;
		var py:Float = 0;
		var down = false;
		var justDown = false;
		var justUp = false;
		var present = false;

		#if FLX_TOUCH
		final touch = FlxG.touches.getFirst();
		if(touch != null) {
			final view = viewCamera ?? scene.camera ?? FlxG.camera;
			touch.getViewPosition(view, point);
			px = point.x;
			py = point.y;
			down = touch.pressed;
			justDown = touch.justPressed;
			justUp = touch.justReleased;
			present = true;
		}
		#end
		#if FLX_MOUSE
		if(!present && FlxG.mouse.visible) {
			final view = viewCamera ?? scene.camera ?? FlxG.camera;
			FlxG.mouse.getViewPosition(view, point);
			px = point.x;
			py = point.y;
			down = FlxG.mouse.pressed;
			justDown = FlxG.mouse.justPressed;
			justUp = FlxG.mouse.justReleased;
			present = true;
		}
		#end

		lastHit = present ? pickAt(px, py) : null;
		final model:Null<FoxModel> = lastHit == null ? null : cast lastHit.object;
		if(model != hovered) {
			if(hovered != null) onOut.dispatch(hovered);
			hovered = model;
			if(model != null) onOver.dispatch(model);
		}

		if(justDown && model != null) {
			pressedModel = model;
			pressHit = lastHit;
			pressX = px;
			pressY = py;
			onPress.dispatch(model, lastHit);
		}

		if(justUp || (!down && pressedModel != null)) {
			final released = pressedModel;
			pressedModel = null;
			if(released != null) {
				onRelease.dispatch(released);
				final dx = px - pressX;
				final dy = py - pressY;
				if(released == model && dx * dx + dy * dy <= clickSlop * clickSlop) onClick.dispatch(released, lastHit ?? pressHit);
			}
		}
	}

	function activeCamera():Null<FoxCamera> {
		if(foxCamera != null) return foxCamera;
		if(scene == null) return null;
		for(cam in scene.foxCameras) if(cam != null && cam.active) return cam;
		return null;
	}

	public override function destroy() {
		onOver.removeAll();
		onOut.removeAll();
		onPress.removeAll();
		onRelease.removeAll();
		onClick.removeAll();
		point.put();
		hovered = null;
		pressedModel = null;
		scene = null;
		foxCamera = null;
		super.destroy();
	}
}
