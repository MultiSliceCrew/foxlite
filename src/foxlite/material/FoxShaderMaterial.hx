package foxlite.material;

import foxlite.FoxShader;
import foxlite.texture.FoxTexture;
import flixel.util.FlxColor;

class FoxShaderMaterial {
	public static final DEFAULT_DISPLACE:String = 'vec3 displace(vec3 position, vec3 normal) { return position; }\n';

	public static final VERTEX_TEMPLATE:String = '#pragma opengl
#include "foxlite/inc/foxlite.glsl"
#include "foxlite/inc/material.glsl"
#include "foxlite/inc/mesh.glsl"
#include "foxlite/inc/armature.glsl"
#include "foxlite/inc/effects.glsl"
uniform float uIntensity;
varying vec3 vLocalPosition;
varying vec3 vWorldPosition;
%DISPLACE%
void main(void) {
	foxlite_TexCoordv = foxlite_TexCoord * uvScale + uvOffset;
	foxlite_Colorv = foxlite_Color * color;
	mat4 worldTransform = model;
	if(uInstanced) {
		foxlite_Colorv *= foxlite_InstanceColor;
		worldTransform = worldTransform * foxlite_InstanceTransform;
	}
	mat4 fmodelView = view * worldTransform;
	if(uSkinned) fmodelView = fmodelView * skin();
	vec3 local = displace(foxlite_Position.xyz, foxlite_Normal);
	vLocalPosition = local;
	vWorldPosition = (worldTransform * vec4(local, 1.0)).xyz;
	viewPosition = fmodelView * vec4(local, 1.0);
	modelViewNormal = normalize(mat3(fmodelView[0].xyz, fmodelView[1].xyz, fmodelView[2].xyz) * foxlite_Normal);
	gl_Position = projection * viewPosition;
}
';

	public static final FRAGMENT_HEADER:String = '#pragma opengl
#include "foxlite/inc/foxlite.glsl"
#include "foxlite/inc/material.glsl"
#include "foxlite/inc/effects.glsl"
uniform float uIntensity;
varying vec3 vLocalPosition;
varying vec3 vWorldPosition;
float fresnel(float power) {
	return pow(1.0 - abs(dot(normalize(modelViewNormal), normalize(-viewPosition.xyz))), power);
}
vec4 albedo() {
#ifdef SOLID
	return foxlite_Colorv;
#else
	return texture2D(bitmap, foxlite_TexCoordv) * foxlite_Colorv;
#endif
}
';

	public static function shader(fragment:String, ?displace:String, ?flags:Array<String>):FoxShader {
		final vert = StringTools.replace(VERTEX_TEMPLATE, "%DISPLACE%", displace ?? DEFAULT_DISPLACE);
		return FoxShader.fromSources(vert, FRAGMENT_HEADER + fragment, flags);
	}

	public static function create(fragment:String, ?displace:String, ?flags:Array<String>, ?texture:FoxTexture):FoxMaterial {
		final shaderFlags = flags != null ? flags.copy() : [];
		if(texture == null && !shaderFlags.contains("SOLID")) shaderFlags.push("SOLID");
		final material = FoxMaterial.create(shader(fragment, displace, shaderFlags));
		material.setParam("uIntensity", 1.0);
		if(texture != null) material.textures.set("bitmap", texture);
		return material;
	}

	public static function hologram(tint:FlxColor = 0xFF55DDFF, lineDensity:Float = 40, ?texture:FoxTexture):FoxMaterial {
		final material = create('
uniform vec3 uTint;
uniform float uLineDensity;
void main(void) {
	vec4 base = albedo();
	float rim = fresnel(2.0);
	float lines = sin((vWorldPosition.y * uLineDensity - foxTime * 4.0)) * 0.5 + 0.5;
	float flicker = 0.85 + 0.15 * fx_noise(vec2(foxTime * 10.0, 0.0));
	vec3 col = uTint * (0.25 + rim * 1.5) + base.rgb * 0.2;
	float alpha = clamp((0.25 + rim + lines * 0.35) * flicker * uIntensity, 0.0, 1.0) * base.a;
	gl_FragColor = vec4(col * alpha, alpha);
}', null, null, texture);
		material.setParam("uTint", [tint.redFloat, tint.greenFloat, tint.blueFloat]);
		material.setParam("uLineDensity", lineDensity);
		material.blendMode = FoxBlendMode.ADD;
		material.depthWrite = false;
		return material;
	}

	public static function dissolve(edgeColor:FlxColor = 0xFFFF7A1A, edgeWidth:Float = 0.06, scale:Float = 6, ?texture:FoxTexture):FoxMaterial {
		final material = create('
uniform float uProgress;
uniform float uEdgeWidth;
uniform float uScale;
uniform vec3 uEdgeColor;
void main(void) {
	vec4 base = albedo();
	float n = fx_fbm(foxlite_TexCoordv * uScale);
	if(n < uProgress) discard;
	float edge = 1.0 - smoothstep(0.0, uEdgeWidth, n - uProgress);
	base.rgb = mix(base.rgb, uEdgeColor * 2.0, edge * step(0.001, uProgress));
	gl_FragColor = base;
}', null, null, texture);
		material.setParam("uProgress", 0.0);
		material.setParam("uEdgeWidth", edgeWidth);
		material.setParam("uScale", scale);
		material.setParam("uEdgeColor", [edgeColor.redFloat, edgeColor.greenFloat, edgeColor.blueFloat]);
		return material;
	}

	public static function toon(steps:Float = 3, lightDirection:Array<Float> = null, outline:Float = 0.35, ?texture:FoxTexture):FoxMaterial {
		final material = create('
uniform float uSteps;
uniform vec3 uLightDir;
uniform float uOutline;
void main(void) {
	vec4 base = albedo();
	vec3 n = normalize(modelViewNormal);
	vec3 l = normalize(mat3(view[0].xyz, view[1].xyz, view[2].xyz) * uLightDir);
	float d = max(dot(n, l), 0.0);
	float shade = floor(d * uSteps + 0.5) / uSteps;
	base.rgb *= 0.35 + 0.65 * shade;
	base.rgb *= 1.0 - step(1.0 - uOutline, fresnel(1.0)) * 0.85;
	gl_FragColor = base;
}', null, null, texture);
		material.setParam("uSteps", steps);
		material.setParam("uLightDir", lightDirection ?? [0.4, 0.8, 0.5]);
		material.setParam("uOutline", outline);
		return material;
	}

	public static function wobble(amplitude:Float = 0.08, frequency:Float = 3, speed:Float = 2, ?texture:FoxTexture):FoxMaterial {
		final material = create('
void main(void) {
	gl_FragColor = albedo();
}', '
uniform float uAmplitude;
uniform float uFrequency;
uniform float uSpeed;
vec3 displace(vec3 position, vec3 normal) {
	float w = sin(position.y * uFrequency + foxTime * uSpeed) + cos(position.x * uFrequency * 0.8 + foxTime * uSpeed * 1.2);
	return position + normal * w * uAmplitude * uIntensity;
}
', null, texture);
		material.setParam("uAmplitude", amplitude);
		material.setParam("uFrequency", frequency);
		material.setParam("uSpeed", speed);
		return material;
	}

	public static function gradient(top:FlxColor = 0xFF9B59FF, bottom:FlxColor = 0xFF1A0B33, height:Float = 2, ?texture:FoxTexture):FoxMaterial {
		final material = create('
uniform vec3 uTop;
uniform vec3 uBottom;
uniform float uHeight;
void main(void) {
	vec4 base = albedo();
	float t = clamp(vLocalPosition.y / max(uHeight, 0.0001) + 0.5, 0.0, 1.0);
	base.rgb *= mix(uBottom, uTop, t);
	gl_FragColor = base;
}', null, null, texture);
		material.setParam("uTop", [top.redFloat, top.greenFloat, top.blueFloat]);
		material.setParam("uBottom", [bottom.redFloat, bottom.greenFloat, bottom.blueFloat]);
		material.setParam("uHeight", height);
		return material;
	}
}
