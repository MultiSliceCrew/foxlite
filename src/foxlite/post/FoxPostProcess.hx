package foxlite.post;

import foxlite.FoxModel;
import foxlite.FoxShader;
import foxlite.material.FoxBlendMode;
import foxlite.material.FoxMaterial;
import foxlite.mesh.FoxQuadMesh;
import foxlite.texture.FoxTexture;

class FoxPostProcess extends FoxModel {

	public var renderPriority(get, set):Int;
	public var input(get, set):FoxTexture;
	public var samplers(get, never):Map<String, FoxTexture>;
	public var shader(get, set):FoxShader;
	public var material(get, set):FoxMaterial;
	public var time:Float = 0;
	public var timeScale:Float = 1;
	public var intensity(default, set):Float = 1;
	public var paused:Bool = false;

	public static function fromFragment(fragment:String, priority:Int = 1000, ?flags:Array<String>):FoxPostProcess {
		return new FoxPostProcess(FoxShader.fromSources(VERTEX_SOURCE, FRAGMENT_HEADER + fragment, flags), priority);
	}

	public static final VERTEX_SOURCE:String = '#pragma opengl\n#include "foxlite/inc/composite.vert"\n';
	public static final FRAGMENT_HEADER:String = '#pragma opengl\n#include "foxlite/inc/foxlite.glsl"\n#include "foxlite/inc/material.glsl"\n#include "foxlite/inc/effects.glsl"\nuniform float iTime;\nuniform float uIntensity;\n';

	public function new(shader_:FoxShader, priority:Int=1000) {
		super();
		name = "FoxPostProcess";

		var _material = FoxMaterial.create(shader_);
		_material.depthTest = false; // Also disables depth write
		_material.depthWrite = false; // Also disables depth write
		_material.depthFunc = 0; // never
		_material.blendMode = FoxBlendMode.NONE;

		var quad = new FoxQuadMesh(2, 2, _material); // Origin is at 0,0
		addMesh(quad);
		renderPriority = priority;
		frustumCulling = false;
		material.setParam("iTime", 0.0);
		material.setParam("uIntensity", 1.0);
	}

	public override function update(dt:Float) {
		if(paused) return;
		time += dt * timeScale;
		material?.setParam("iTime", time);
	}

	public function setUniform(name:String, value:Dynamic):FoxPostProcess {
		material?.setParam(name, value);
		return this;
	}

	public function getUniform(name:String):Dynamic {
		return material?.getParam(name);
	}

	public function setSampler(name:String, texture:FoxTexture):FoxPostProcess {
		samplers?.set(name, texture);
		return this;
	}

	public function resetTime():FoxPostProcess {
		time = 0;
		material?.setParam("iTime", 0.0);
		return this;
	}

	private function set_intensity(v:Float):Float {
		intensity = v;
		material?.setParam("uIntensity", v);
		return v;
	}

	private function get_input():FoxTexture {
		return meshes[0]?.material?.textures?.get("bitmap");
	}

	private function set_input(v:FoxTexture):FoxTexture {
		meshes[0]?.material?.textures?.set("bitmap", v);
		return v;
	}

	private function get_renderPriority():Int {
		return meshes[0]?.material?.renderPriority ?? -1;
	}

	private function set_renderPriority(v:Int):Int {
		if(meshes[0]?.material != null) meshes[0].material.renderPriority = v;
		return v;
	}

	private function get_samplers():Map<String, FoxTexture> {
		return meshes[0]?.material?.textures;
	}

	private function get_shader():FoxShader {
		return meshes[0]?.material?.shader;
	}

	private function set_shader(v:FoxShader):FoxShader {
		if(meshes[0]?.material != null) meshes[0].material.shader = v;
		return v;
	}

	private function get_material():FoxMaterial {
		return meshes[0]?.material;
	}

	private function set_material(v:FoxMaterial):FoxMaterial {
		if(meshes[0] != null) meshes[0].material = v;
		return v;
	}
}