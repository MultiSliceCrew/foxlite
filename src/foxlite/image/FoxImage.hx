package foxlite.image;

import foxlite.FoxLog;
import foxlite.FoxModel;
import foxlite.FoxShader;
import foxlite.material.FoxBlendMode;
import foxlite.material.FoxMaterial;
import foxlite.material.FoxTriangleFace;
import foxlite.texture.FoxTexture;
import foxlite.texture.FoxTextureFilter;
import openfl.display.BitmapData;
import openfl.utils.Assets;

enum abstract FoxImageMode(Int) from Int to Int {
	/** A flat card. **/
	var FLAT = 0;

	/** A relief pushed out by a depth map or by the brightness of the picture. **/
	var RELIEF = 1;

	/** A thick cutout of the opaque shape. **/
	var EXTRUDED = 2;
}

typedef FoxImageOptions = {
	/** World size of one pixel. Default `0.01`. **/
	@:optional var pixelSize:Float;

	/** How far the relief comes out, in world units. Default `0.5`. **/
	@:optional var depth:Float;

	/** Depth map for `RELIEF`. White is near unless `invertDepth` is set. **/
	@:optional var depthMap:BitmapData;

	@:optional var invertDepth:Bool;

	/** Grid cells along the longer side for `RELIEF`. Default `96`. **/
	@:optional var segments:Int;

	/** Blur passes over the depth, so the relief has no steps. Default `1`. **/
	@:optional var smoothing:Int;

	/** Thickness for `EXTRUDED`. Default `0.1`. **/
	@:optional var thickness:Float;

	/** Cells along the longer side for `EXTRUDED`. Default `64`. **/
	@:optional var resolution:Int;

	/** Pixels with less alpha than this are cut out. Default `0.5` for `EXTRUDED`, `0.05` otherwise. **/
	@:optional var alphaThreshold:Float;

	/** Nearest filtering, for pixel art. **/
	@:optional var pixelArt:Bool;

	/** Lights the picture the same from both sides, like paper. Default `true`. **/
	@:optional var unlitBack:Bool;
}

/**
	A picture in the 3D scene: flat, as a relief, or as a thick cutout.

	```haxe
	var card = new FoxImage("assets/images/bf.png", EXTRUDED, {thickness: 0.15});
	scene.add(card);
	```
**/
class FoxImage extends FoxModel {
	public var bitmap(default, null):BitmapData = null;
	public var mode(default, null):FoxImageMode = FLAT;
	public var options(default, null):FoxImageOptions;
	public var material(default, null):FoxMaterial = null;
	public var texture(default, null):FoxTexture = null;
	public var imageMesh(default, null):FoxImageMesh = null;

	public var imageWidth(get, never):Float;
	public var imageHeight(get, never):Float;

	public function new(?image:Dynamic, mode:FoxImageMode = FLAT, ?options:FoxImageOptions, ?material_:FoxMaterial) {
		super();
		name = "FoxImage";
		this.mode = mode;
		this.options = options ?? {};
		material = material_;
		if (image != null) load(image);
	}

	/**
		Uses a picture: a `BitmapData` or the path of an image asset.
	**/
	public function load(image:Dynamic):FoxImage {
		final data:Null<BitmapData> = Std.isOfType(image, BitmapData) ? cast image : (Std.isOfType(image, String) ? loadBitmap(cast image) : null);
		if (data == null) {
			FoxLog.warning('FoxImage', 'Could not load the image: ${image}');
			return this;
		}
		bitmap = data;
		texture = FoxTexture.fromBitmapData(bitmap);
		if (texture != null && options.pixelArt == true) texture.filter = FoxTextureFilter.NEAREST;
		if (material == null) material = createMaterial();
		material.textures.set("bitmap", texture);
		material.alphaScissor = threshold();
		rebuild();
		return this;
	}

	/**
		Switches between flat, relief and extruded, optionally with new options.
	**/
	public function setMode(mode:FoxImageMode, ?options:FoxImageOptions):FoxImage {
		this.mode = mode;
		if (options != null) this.options = options;
		if (material != null) material.alphaScissor = threshold();
		rebuild();
		return this;
	}

	/**
		Changes how far a relief comes out, or how thick a cutout is, and builds it again.
	**/
	public function setDepth(value:Float):FoxImage {
		if (mode == EXTRUDED) options.thickness = value;
		else options.depth = value;
		rebuild();
		return this;
	}

	public function setDepthMap(map:Null<BitmapData>, invert:Bool = false):FoxImage {
		options.depthMap = map;
		options.invertDepth = invert;
		if (mode == RELIEF) rebuild();
		return this;
	}

	public function rebuild():Void {
		if (bitmap == null) return;
		if (imageMesh != null) {
			removeMesh(imageMesh);
			imageMesh.destroy();
			imageMesh = null;
		}
		final pixelSize = options.pixelSize ?? 0.01;
		imageMesh = switch (mode) {
			case RELIEF:
				FoxImageMesh.relief(bitmap, options.depthMap, options.depth ?? 0.5, pixelSize, options.segments ?? 96, options.invertDepth == true,
					options.smoothing ?? 1, material);
			case EXTRUDED:
				FoxImageMesh.extruded(bitmap, options.thickness ?? 0.1, pixelSize, options.resolution ?? 64, options.alphaThreshold ?? 0.5, true, material);
			default:
				FoxImageMesh.flat(bitmap, pixelSize, 1, material);
		}
		addMesh(imageMesh);
	}

	function threshold():Float {
		return options.alphaThreshold ?? (mode == EXTRUDED ? 0.5 : 0.05);
	}

	function createMaterial():FoxMaterial {
		final mat = FoxMaterial.create(FoxShader.fromAsset(FoxShader.BASIC));
		mat.blendMode = FoxBlendMode.MIX;
		mat.culling = FoxTriangleFace.NONE;
		mat.shadowCulling = FoxTriangleFace.NONE;
		if (options.unlitBack != false) mat.setParam("uScattering", 1.0);
		return mat;
	}

	static function loadBitmap(path:String):Null<BitmapData> {
		try {
			if (Assets.exists(path)) return Assets.getBitmapData(path);
			#if sys
			if (sys.FileSystem.exists(path)) return BitmapData.fromFile(path);
			#end
		}
		catch (e:Dynamic) {}
		return null;
	}

	function get_imageWidth():Float {
		return imageMesh?.imageWidth ?? 0;
	}

	function get_imageHeight():Float {
		return imageMesh?.imageHeight ?? 0;
	}

	public override function destroy() {
		if (texture != null) texture.destroy();
		texture = null;
		bitmap = null;
		super.destroy();
	}
}
