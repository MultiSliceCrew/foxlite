package foxlite;

import flixel.util.FlxColor;
import foxlite.FoxBasic;
import foxlite.FoxCamera;
import foxlite.environment.FoxEnvironment;
import foxlite.funkin.FoxExtendableSprite;
import foxlite.funkin.PolymodUtils;
import foxlite.group.FoxGroup;
import foxlite.group.FoxTypedGroup;
import foxlite.material.FoxMaterial;
import foxlite.mesh.FoxMesh;
import foxlite.renderer.FoxRenderer;
import foxlite.flixel.FlxTypedSignalImpl;
import foxlite.system.FoxDrawTree;
import foxlite.system.FoxDrawTreeNode;
import foxlite.texture.FoxFramebuffer;
import foxlite.texture.FoxTexture;
import haxe.ds.BalancedTree;
import haxe.ds.StringMap;
import lime.math.Vector2;
import openfl.display3D.Context3D;
import openfl.geom.Vector3D;

import foxlite.physics.FoxPhysicsWorldBase;

class FoxScene extends FoxExtendableSprite {

	/**
		Scene render targets.
		You can add multiple of them and use them in your passes / shaders.
	*/
	public var renderTargets:Map<String, FoxFramebuffer> = new StringMap();
	
	/**
		Scene output target, this will be used as `pixels` for the sprite.

		For it to take effect, see `setOutputDisplay()`
	**/
	public var output:String = "default";
	
	/**
		This is the color index for the `colorBuffers` render target.
		Must be set to 0 if MRTs are not supported.

		For it to take effect, see `setOutputDisplay()`
	**/
	public var outputColorIndex:Int = 0;

	/**
		A FoxGroup containing all of foxlite's active objects (including other groups)
	**/
	public var foxGroup:FoxTypedGroup<FoxBasic> = #if !foxlite_polymod new FoxGroup(); #else PolymodUtils.getFoxGroup(); #end

	/**
		An array containing `FoxCamera`s, this is intended to be used globally
	**/
	public var foxCameras:Array<FoxCamera> = [];

	/**
		The scene environment.

		This is just a holder object for global environment variables, such as sky textures.
		Note: Subject to change in the future.
	**/
	public var environment:FoxEnvironment = new FoxEnvironment();
	
	/**
		The physics world container for this scene, this handles all physics
		related functions
	**/
	public var physicsWorld(default, set):FoxPhysicsWorldBase;

	function set_physicsWorld(v:FoxPhysicsWorldBase):FoxPhysicsWorldBase {
		if(v == null) {
			if(this.physicsWorld != null) this.physicsWorld.onPhysicsUpdate = null;
		}
		else v.onPhysicsUpdate = foxGroup.physicsUpdate;
		this.physicsWorld = v;
		return v;
	}

	/**
	* An array of `BalancedTree` containing sorted `FoxDrawTree` for drawing.
	* It is calculated per frame and processed per camera.
	*
	* Draw groups consist of a collection of materials and meshes that can be drawn at once in a target.
	* This target must exist on the scene as a `FoxFramebuffer` in the `renderTargets` map.
	*
	* You can sort materials by priority for each group, but later groups will be draw called after previous ones.
	* 
	* Draw groups are meant to be used for post-processing, offscreen rendering and shadow passes. 
	* For example rendering a single mesh to a noise texture and then using that texture in the next group.
	*/
	public var drawGroups #if !foxlite_polymod : Array<FoxDrawTree> #end = [new BalancedTree()];

	public var __width:Float = 0;
	public var __height:Float = 0;
	public var timeScale:Float = 1.0;

	public var context:Context3D;

	public var onFramebufferResized:FlxTypedSignalImpl<(width:Int, height:Int)->Void> = new FlxTypedSignalImpl();
	public var onPreDraw:FlxTypedSignalImpl<()->Void> = new FlxTypedSignalImpl();
	public var onPostDraw:FlxTypedSignalImpl<()->Void> = new FlxTypedSignalImpl();
	public var shaderTime:Float = 0;
	public var shaderTimeScale:Float = 1;

	public function new(width:Int, height:Int) {
		super();
		context = FoxRenderer.getContext();
		flipY = true; // Flixel uses flipped Y UVs, so we flip it
		foxGroup.scene = this;

		setupBuffers(width, height); 
	}

	public inline function add(member:FoxBasic):FoxBasic {
		return foxGroup.add(member);
	}

	public inline function insert(pos:Int, member:FoxBasic):FoxBasic {
		return foxGroup.insert(pos, member);
	}

	public inline function remove(member:FoxBasic, splice:Bool=true):FoxBasic {
		return foxGroup.remove(member, splice);
	}

	// Setup default back buffer
	public function setupBuffers(width:Int, height:Int) {
		if(__width == width && __height == height) return;
		__width = width;
		__height = height;

		var backBuffer:FoxFramebuffer = renderTargets.get("default");
		
		if(backBuffer == null) {
			backBuffer = FoxFramebuffer.create3D(width, height, true);
			renderTargets.set("default", backBuffer);
		}
		else backBuffer.resize(width, height);
		
		setOutputDisplay(output, outputColorIndex);

		onFramebufferResized.dispatch(width, height);
	}

	/**

	**/
	public function setOutputDisplay(bufferName:String, colorIdx:Int=0) {
		pixels = renderTargets.get(bufferName)?.colorBuffers[colorIdx]?.asBitmapData();
		output = bufferName;
		outputColorIndex = colorIdx;
	}

	// Stop culling
	public override function isOnScreen(?camera):Bool {
		return true;
	}

	/**
		Counts what the scene holds, to find out why something is not showing up.
	**/
	public function stats():{models:Int, visible:Int, meshes:Int, emptyModels:Int, flixelSprites:Int, flixelSpritesWithoutFrame:Int} {
		var result = {models: 0, visible: 0, meshes: 0, emptyModels: 0, flixelSprites: 0, flixelSpritesWithoutFrame: 0};
		function walk(member:Dynamic):Void {
			if(member == null) return;
			if(Std.isOfType(member, FoxModel)) {
				final model:FoxModel = cast member;
				result.models++;
				if(model.visible) result.visible++;
				final count = model.meshes == null ? 0 : model.meshes.length;
				result.meshes += count;
				if(count == 0) result.emptyModels++;
				if(Std.isOfType(member, foxlite.flixel.FoxFlxSprite)) {
					result.flixelSprites++;
					final sprite:foxlite.flixel.FoxFlxSprite = cast member;
					if(sprite.sprite == null || sprite.sprite.frame == null) result.flixelSpritesWithoutFrame++;
				}
			}
			final children:Dynamic = Reflect.field(member, "members");
			if(children != null && Std.isOfType(children, Array)) {
				for(child in (children : Array<Dynamic>)) walk(child);
			}
		}
		walk(foxGroup);
		return result;
	}

	/**
		A readable report of the renderer, the cameras and the scene contents.
	**/
	public function describe():String {
		final lines:Array<String> = [];
		lines.push('Renderer: ${FoxRenderer.initialized ? "ready" : "not initialized"}, context ${FoxRenderer.context != null ? "ok" : "missing"}, ${FoxRenderer.renderContext} ${FoxRenderer.glDeviceName}');
		lines.push('Last frame: ${FoxRenderer.drawCalls} draw calls, ${FoxRenderer.verticesDrawn} vertices');
		try {
			lines.push('GL: ${FoxRenderer.getGLVersion()}, GLSL ${FoxRenderer.getGLSLVersion()}');
		}
		catch(_:Dynamic) {}
		final target = renderTargets.get(output);
		if(target != null) lines.push('Output framebuffer: ${target.complete ? "complete" : "INCOMPLETE"}, depth ${target.hasDepth ? (target.usesDepthRenderbuffer ? "renderbuffer" : "texture") : "none"}');
		for(issue in FoxRenderer.issues) lines.push('Problem: $issue');
		lines.push('Scene: ${__width}x${__height}, shown ${Math.round(width)}x${Math.round(height)} at ${Math.round(x)}, ${Math.round(y)}, visible $visible, alpha $alpha, output "$output" ${pixels != null ? "ok" : "missing"}');
		for(cam in foxCameras) {
			if(cam == null) continue;
			lines.push('Camera "${cam.name}": at ${round(cam.x)}, ${round(cam.y)}, ${round(cam.z)} angle ${round(cam.angleX)}, ${round(cam.angleY)}, ${round(cam.angleZ)} fov ${round(cam.fov)} near ${cam.near} far ${cam.far} ${cam.visible ? "" : "(hidden)"} passes ${cam.passes.length}');
		}
		final counts = stats();
		lines.push('Models: ${counts.models} (${counts.visible} visible, ${counts.emptyModels} without meshes), meshes ${counts.meshes}');
		if(counts.flixelSprites > 0) lines.push('Flixel sprites: ${counts.flixelSprites} (${counts.flixelSpritesWithoutFrame} without a frame)');
		#if lime
		try {
			final error = lime.graphics.opengl.GL.getError();
			if(error != 0) lines.push('GL error: 0x${StringTools.hex(error)}');
		}
		catch(_:Dynamic) {}
		#end
		return lines.join("\n");
	}

	static inline function round(value:Float):Float {
		return Math.round(value * 100) / 100;
	}

	/**
		Finds the closest model hit by a ray, using each model's bounding box.
		Get a ray from the pointer with `FoxCamera.screenRay`.

		@param layers Only models on these layers count, all of them by default
		@param filter Return false to skip a model
	**/
	public function raycast(ray:foxlite.math.FoxRay, ?layers:FoxLayer, ?filter:FoxModel->Bool):Null<foxlite.math.FoxRay.FoxRayHit> {
		final hits = raycastAll(ray, layers, filter);
		return hits.length > 0 ? hits[0] : null;
	}

	/**
		Every model hit by a ray, closest first.
	**/
	public function raycastAll(ray:foxlite.math.FoxRay, ?layers:FoxLayer, ?filter:FoxModel->Bool):Array<foxlite.math.FoxRay.FoxRayHit> {
		final hits:Array<foxlite.math.FoxRay.FoxRayHit> = [];
		final box = new foxlite.culling.BoundingBox();
		function walk(member:Dynamic):Void {
			if(member == null) return;
			if(Std.isOfType(member, FoxModel)) {
				final model:FoxModel = cast member;
				if(model.visible && !model.__destroyed && (layers == null || ((cast model.layers : Int) & (cast layers : Int)) != 0) && (filter == null || filter(model))) {
					model.cacheBounds.getTransformed(model.transform, box);
					final distance = ray.intersectBounds(box);
					if(distance >= 0) hits.push({object: model, distance: distance, point: ray.at(distance)});
				}
			}
			final children:Dynamic = Reflect.field(member, "members");
			if(children != null && Std.isOfType(children, Array)) {
				for(child in (children : Array<Dynamic>)) walk(child);
			}
		}
		walk(foxGroup);
		hits.sort((a, b) -> a.distance < b.distance ? -1 : (a.distance > b.distance ? 1 : 0));
		return hits;
	}

	public override function update(elapsed:Float) {
		elapsed *= timeScale;
		super.update(elapsed);
		shaderTime += elapsed * shaderTimeScale;

		for(cam in foxCameras) if(cam.active) cam.update(elapsed);

		physicsWorld?.update(elapsed);
		foxGroup.update(elapsed);
	}

	public override function draw() {
		FoxRenderer.begin();
		onPreDraw.dispatch();

		for(cam in foxCameras) {
			if(!cam.visible) continue;
			cam.lightData?.clearLights();
			cam.scene = this;

			// Draw call for our members before actual rendering
			// This now computes frustum culling aswell
			foxGroup.draw(cam);

			// Prepare draw groups, now moved here if any model dynamically changed its visibility
			if(FoxRenderer.mustRebuildDrawGroups) buildDrawGroups();

			cam.lightData?.prepareLights(cam);
			cam.render(drawGroups);
		}

		onPostDraw.dispatch();
		FoxRenderer.backToFlixel();
		super.draw();
	}

	/**
		Adds a draw group to the `drawGroups` list

		@returns the new draw group index
	**/
	public inline function addDrawGroup():Int {
		return drawGroups.push(new BalancedTree()) - 1;
	}

	/**
	* Computes the draw groups indexed by materials.
	*
	* Helps reducing draw calls and state switches, also makes sequential post-processing easier.
	*/
	public function buildDrawGroups():Array<FoxDrawTree> {
		for(g in drawGroups) g.clear(); 
		foxGroup.pushDrawData(this);
		return drawGroups;
	}

	/**
		Adds a material along with a mesh to be drawn by `groups`, providing a `FoxObject` for transforms.

		If the material already exists in the group, the mesh is added to its draw tree instead.

		Intended for internal use, make sure you know what you're doing if you're using this!
	**/

	// This function can and will thrash a lot of memory because it's creating nodes every time
	// A good practice would be to recycle them, but that would require creating a custom BalancedTree and tree nodes
	// And as you may know at this point, HScript really doesn't like too many instructions in loops
	// so, this is a sacrifice we make to stick to the bare metal
	public function addToDrawGroups(material:FoxMaterial, mesh:FoxMesh, groups:Array<Int>, member:FoxModel) {
		for(g in groups) {
			var tree = drawGroups[g];
			if(tree == null) continue;

			// If node exists, get it
			// otherwise add it to the tree
			var node = tree.get(material.__tid);
			if(node == null) {
				node = new FoxDrawTreeNode(material);
				tree.set(material.__tid, node);
				FoxRenderer.allocationsThisFrame += 2; // 2 to account for balancing processing inside tree.set()
			}
					
			node.meshes.push(mesh);
			node.models.push(member);
		}
	}
	
	public function disposeBuffers() {
		for(target in renderTargets) target?.destroy(true);
		renderTargets.clear();
	}

	public override function destroy() {
		while(foxCameras.length > 0) {
			var cam = foxCameras.pop();
			cam.destroy();
		}
		environment.destroy();
		foxGroup.destroy();
		disposeBuffers();
		super.destroy();
	}
}