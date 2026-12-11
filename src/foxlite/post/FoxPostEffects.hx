package foxlite.post;

import lime.math.Vector2;

class FoxPostEffects {
	public static function passthrough(priority:Int = 1000):FoxPostProcess {
		return FoxPostProcess.fromFragment('
void main(void) {
	gl_FragColor = texture2D(bitmap, foxlite_TexCoordv);
}', priority);
	}

	public static function vignette(strength:Float = 0.6, radius:Float = 0.75, softness:Float = 0.45, priority:Int = 1000):FoxPostProcess {
		final fx = FoxPostProcess.fromFragment('
uniform float uStrength;
uniform float uRadius;
uniform float uSoftness;
void main(void) {
	vec4 col = texture2D(bitmap, foxlite_TexCoordv);
	vec2 uv = foxlite_TexCoordv - 0.5;
	uv.x *= iResolution.x / max(iResolution.y, 1.0);
	float v = smoothstep(uRadius, uRadius - uSoftness, length(uv));
	col.rgb *= mix(1.0, v, uStrength * uIntensity);
	gl_FragColor = col;
}', priority);
		return fx.setUniform("uStrength", strength).setUniform("uRadius", radius).setUniform("uSoftness", softness);
	}

	public static function chromaticAberration(amount:Float = 0.004, priority:Int = 1000):FoxPostProcess {
		final fx = FoxPostProcess.fromFragment('
uniform float uAmount;
void main(void) {
	vec2 uv = foxlite_TexCoordv;
	vec2 dir = (uv - 0.5) * uAmount * uIntensity;
	vec4 base = texture2D(bitmap, uv);
	float r = texture2D(bitmap, uv + dir).r;
	float b = texture2D(bitmap, uv - dir).b;
	gl_FragColor = vec4(r, base.g, b, base.a);
}', priority);
		return fx.setUniform("uAmount", amount);
	}

	public static function grayscale(amount:Float = 1, priority:Int = 1000):FoxPostProcess {
		final fx = FoxPostProcess.fromFragment('
uniform float uAmount;
void main(void) {
	vec4 col = texture2D(bitmap, foxlite_TexCoordv);
	col.rgb = mix(col.rgb, vec3(fx_luma(col.rgb)), clamp(uAmount * uIntensity, 0.0, 1.0));
	gl_FragColor = col;
}', priority);
		return fx.setUniform("uAmount", amount);
	}

	public static function pixelate(pixelSize:Float = 6, priority:Int = 1000):FoxPostProcess {
		final fx = FoxPostProcess.fromFragment('
uniform float uPixelSize;
void main(void) {
	vec2 size = vec2(max(uPixelSize * uIntensity, 1.0)) / max(iResolution, vec2(1.0));
	vec2 uv = (floor(foxlite_TexCoordv / size) + 0.5) * size;
	gl_FragColor = texture2D(bitmap, uv);
}', priority);
		return fx.setUniform("uPixelSize", pixelSize);
	}

	public static function scanlines(density:Float = 1.5, strength:Float = 0.25, speed:Float = 30, priority:Int = 1000):FoxPostProcess {
		final fx = FoxPostProcess.fromFragment('
uniform float uDensity;
uniform float uStrength;
uniform float uSpeed;
void main(void) {
	vec4 col = texture2D(bitmap, foxlite_TexCoordv);
	float line = sin((foxlite_TexCoordv.y * iResolution.y / uDensity + iTime * uSpeed) * PI);
	col.rgb *= 1.0 - (line * 0.5 + 0.5) * uStrength * uIntensity;
	gl_FragColor = col;
}', priority);
		return fx.setUniform("uDensity", density).setUniform("uStrength", strength).setUniform("uSpeed", speed);
	}

	public static function glitch(amount:Float = 0.02, blockSize:Float = 24, priority:Int = 1000):FoxPostProcess {
		final fx = FoxPostProcess.fromFragment('
uniform float uAmount;
uniform float uBlockSize;
void main(void) {
	vec2 uv = foxlite_TexCoordv;
	float t = floor(iTime * 12.0);
	float row = floor(uv.y * iResolution.y / uBlockSize);
	float n = fx_hash(vec2(row, t));
	float shift = step(0.85, n) * (fx_hash(vec2(t, row)) - 0.5) * uAmount * uIntensity * 4.0;
	vec4 col = texture2D(bitmap, vec2(uv.x + shift, uv.y));
	col.r = texture2D(bitmap, vec2(uv.x + shift + uAmount * uIntensity, uv.y)).r;
	gl_FragColor = col;
}', priority);
		return fx.setUniform("uAmount", amount).setUniform("uBlockSize", blockSize);
	}

	public static function colorGrade(contrast:Float = 1, saturation:Float = 1, brightness:Float = 0, hueShift:Float = 0, priority:Int = 1000):FoxPostProcess {
		final fx = FoxPostProcess.fromFragment('
uniform float uContrast;
uniform float uSaturation;
uniform float uBrightness;
uniform float uHueShift;
void main(void) {
	vec4 col = texture2D(bitmap, foxlite_TexCoordv);
	vec3 graded = (col.rgb - 0.5) * uContrast + 0.5 + uBrightness;
	graded = mix(vec3(fx_luma(graded)), graded, uSaturation);
	vec3 hsv = fx_rgb2hsv(clamp(graded, 0.0, 1.0));
	hsv.x = fract(hsv.x + uHueShift);
	graded = fx_hsv2rgb(hsv);
	col.rgb = mix(col.rgb, graded, uIntensity);
	gl_FragColor = col;
}', priority);
		return fx.setUniform("uContrast", contrast).setUniform("uSaturation", saturation).setUniform("uBrightness", brightness).setUniform("uHueShift", hueShift);
	}

	public static function bloom(threshold:Float = 0.7, strength:Float = 0.8, radius:Float = 3, priority:Int = 1000):FoxPostProcess {
		final fx = FoxPostProcess.fromFragment('
uniform float uThreshold;
uniform float uStrength;
uniform float uRadius;
void main(void) {
	vec2 px = uRadius / max(iResolution, vec2(1.0));
	vec4 base = texture2D(bitmap, foxlite_TexCoordv);
	vec3 glow = vec3(0.0);
	float total = 0.0;
	for(int x = -2; x <= 2; x++) {
		for(int y = -2; y <= 2; y++) {
			vec2 o = vec2(float(x), float(y));
			float w = exp(-dot(o, o) * 0.35);
			vec3 s = texture2D(bitmap, foxlite_TexCoordv + o * px).rgb;
			glow += max(s - uThreshold, 0.0) * w;
			total += w;
		}
	}
	base.rgb += glow / total * uStrength * uIntensity * 4.0;
	gl_FragColor = base;
}', priority);
		return fx.setUniform("uThreshold", threshold).setUniform("uStrength", strength).setUniform("uRadius", radius);
	}

	public static function waves(amplitude:Float = 0.006, frequency:Float = 18, speed:Float = 2, priority:Int = 1000):FoxPostProcess {
		final fx = FoxPostProcess.fromFragment('
uniform float uAmplitude;
uniform float uFrequency;
uniform float uSpeed;
void main(void) {
	vec2 uv = foxlite_TexCoordv;
	uv.x += sin(uv.y * uFrequency + iTime * uSpeed) * uAmplitude * uIntensity;
	uv.y += cos(uv.x * uFrequency * 0.7 + iTime * uSpeed * 1.3) * uAmplitude * uIntensity;
	gl_FragColor = texture2D(bitmap, uv);
}', priority);
		return fx.setUniform("uAmplitude", amplitude).setUniform("uFrequency", frequency).setUniform("uSpeed", speed);
	}

	public static function filmGrain(amount:Float = 0.08, priority:Int = 1000):FoxPostProcess {
		final fx = FoxPostProcess.fromFragment('
uniform float uAmount;
void main(void) {
	vec4 col = texture2D(bitmap, foxlite_TexCoordv);
	float n = fx_hash(foxlite_TexCoordv * iResolution + fract(iTime) * 100.0) - 0.5;
	col.rgb += n * uAmount * uIntensity;
	gl_FragColor = col;
}', priority);
		return fx.setUniform("uAmount", amount);
	}

	public static function radialBlur(amount:Float = 0.05, center:Vector2 = null, priority:Int = 1000):FoxPostProcess {
		final fx = FoxPostProcess.fromFragment('
uniform float uAmount;
uniform vec2 uCenter;
void main(void) {
	vec2 dir = foxlite_TexCoordv - uCenter;
	vec4 col = vec4(0.0);
	for(int i = 0; i < 10; i++) {
		float s = 1.0 - float(i) / 10.0 * uAmount * uIntensity;
		col += texture2D(bitmap, uCenter + dir * s);
	}
	gl_FragColor = col / 10.0;
}', priority);
		return fx.setUniform("uAmount", amount).setUniform("uCenter", center ?? new Vector2(0.5, 0.5));
	}
}
