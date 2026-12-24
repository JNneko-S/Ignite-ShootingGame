/* 焼赫 IGNITE — WebGL GLSL Shader Effects
   ・ヒーロー背面: 和紙の上を漂う墨の煙 + 朱の火の粉 + ポインタのイグナイト軌跡
   ・墨の帯(#about / #download): domain-warped fBM の焼赫炎ゆらぎ + 上昇する火の粉
   ・画面外は IntersectionObserver で自動停止 / prefers-reduced-motion 対応 */
(() => {
  "use strict";
  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const root = document.documentElement;
  const isDark = () => root.getAttribute("data-theme") === "dark";

  const VERT = `
    attribute vec2 a_pos;
    varying vec2 v_uv;
    void main() {
      v_uv = a_pos * 0.5 + 0.5;
      gl_Position = vec4(a_pos, 0.0, 1.0);
    }
  `;

  /* ---- Shader 1: Hero (墨の滲み + 火の粉 + マウス軌跡の焼赫オーラ) ---- */
  const FRAG_HERO = `
    precision mediump float;
    varying vec2 v_uv;
    uniform vec2 u_res;
    uniform float u_time;
    uniform vec2 u_mouse;
    uniform float u_mouse_active;
    uniform float u_dark;

    float hash(vec2 p) {
      p = fract(p * vec2(123.34, 456.21));
      p += dot(p, p + 45.32);
      return fract(p.x * p.y);
    }

    float noise(vec2 p) {
      vec2 i = floor(p);
      vec2 f = fract(p);
      vec2 u = f * f * (3.0 - 2.0 * f);
      return mix(
        mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
        mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
        u.y
      );
    }

    float fbm(vec2 p) {
      float v = 0.0;
      float a = 0.5;
      mat2 m = mat2(0.8, 0.6, -0.6, 0.8);
      for (int i = 0; i < 4; i++) {
        v += a * noise(p);
        p = m * p * 2.03;
        a *= 0.5;
      }
      return v;
    }

    // 上昇する火の粉の層
    float embers(vec2 uv, float t, float scale, float speed) {
      vec2 p = uv * scale;
      p.y -= t * speed;
      p.x += sin(p.y * 0.7 + t * 0.6) * 0.35;
      vec2 id = floor(p);
      vec2 gv = fract(p) - 0.5;
      float rnd = hash(id);
      if (rnd < 0.76) return 0.0;
      vec2 off = (vec2(hash(id + 3.1), hash(id + 7.4)) - 0.5) * 0.55;
      float d = length(gv - off);
      float flicker = 0.6 + 0.4 * sin(t * (3.0 + rnd * 6.0) + rnd * 30.0);
      float size = mix(0.035, 0.09, fract(rnd * 17.3));
      return smoothstep(size, 0.0, d) * flicker;
    }

    void main() {
      vec2 uv = v_uv;
      float aspect = u_res.x / max(u_res.y, 1.0);
      vec2 p = vec2((uv.x - 0.5) * aspect, uv.y - 0.5);

      // ゆるやかなドメインワーピングで墨煙のうねりを作る
      float t = u_time * 0.14;
      vec2 q = vec2(fbm(p * 2.2 + vec2(t, -t * 0.6)), fbm(p * 2.2 + vec2(-t * 0.5, t * 0.8) + 4.1));
      float smoke = fbm(p * 2.6 + q * 1.45 + vec2(0.0, -t * 0.9));

      // 右上(ロゴ周辺)と左下から滲む墨の陰影
      float ink_mask = smoothstep(0.46, 0.82, smoke) * (0.45 + 0.55 * smoothstep(0.2, 0.95, uv.x));

      // ポインタ周りのイグナイト熱気オーラ
      vec2 mp = vec2((u_mouse.x - 0.5) * aspect, u_mouse.y - 0.5);
      float md = length(p - mp);
      float ring = exp(-pow((md - 0.11 - 0.015 * sin(u_time * 3.0)) * 18.0, 2.0));
      float heat = (exp(-md * 5.2) * 0.65 + ring * 0.55) * u_mouse_active;
      heat *= (0.75 + 0.5 * noise(p * 8.0 - vec2(0.0, u_time * 1.8)));

      // 火の粉(2レイヤー)
      vec2 euv = vec2(uv.x * aspect, uv.y);
      float sp = embers(euv, u_time, 11.0, 0.45) * 0.9 + embers(euv + 3.7, u_time, 19.0, 0.72) * 0.55;
      // テキスト左端を邪魔しすぎないよう右寄りと下部に少し強める
      float sp_mask = smoothstep(0.0, 0.85, uv.x + (1.0 - uv.y) * 0.35);
      sp *= (0.45 + 0.55 * sp_mask);

      vec3 col = vec3(0.0);
      float alpha = 0.0;

      if (u_dark < 0.5) {
        // ライト(和紙): 淡い墨の滲み + 朱〜橙の火の粉 + ポインタ熱気
        vec3 ink_col = vec3(0.11, 0.08, 0.07);
        vec3 flame_col = mix(vec3(0.77, 0.14, 0.05), vec3(0.96, 0.48, 0.12), smoke);
        float a_ink = ink_mask * 0.11;
        float a_heat = heat * 0.24;
        float a_sp = sp * 0.72;
        alpha = clamp(a_ink + a_heat + a_sp, 0.0, 0.85);
        col = (ink_col * a_ink + flame_col * (a_heat + a_sp)) / max(alpha, 0.001);
      } else {
        // ダーク(墨夜): 紅蓮の煙 + 輝く火の粉 + ポインタ炎輪
        vec3 crimson = mix(vec3(0.38, 0.05, 0.03), vec3(0.95, 0.36, 0.11), smoothstep(0.45, 0.88, smoke));
        vec3 ember_col = vec3(1.0, 0.64, 0.24);
        float a_smoke = ink_mask * 0.32;
        float a_heat = heat * 0.42;
        float a_sp = sp * 0.92;
        alpha = clamp(a_smoke + a_heat + a_sp, 0.0, 0.92);
        col = (crimson * (a_smoke + a_heat) + ember_col * a_sp) / max(alpha, 0.001);
      }

      gl_FragColor = vec4(col, alpha);
    }
  `;

  /* ---- Shader 2: Dark Band (墨の帯の背面で揺らめく焼赫の残火 & 弾幕トレイル) ---- */
  const FRAG_BAND = `
    precision mediump float;
    varying vec2 v_uv;
    uniform vec2 u_res;
    uniform float u_time;

    float hash(vec2 p) {
      p = fract(p * vec2(234.34, 435.345));
      p += dot(p, p + 34.23);
      return fract(p.x * p.y);
    }

    float noise(vec2 p) {
      vec2 i = floor(p);
      vec2 f = fract(p);
      vec2 u = f * f * (3.0 - 2.0 * f);
      return mix(
        mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
        mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
        u.y
      );
    }

    float fbm(vec2 p) {
      float v = 0.0;
      float a = 0.5;
      for (int i = 0; i < 4; i++) {
        v += a * noise(p);
        p *= 2.02;
        a *= 0.5;
      }
      return v;
    }

    void main() {
      vec2 uv = v_uv;
      float aspect = u_res.x / max(u_res.y, 1.0);
      vec2 p = vec2(uv.x * aspect, uv.y);

      float t = u_time * 0.22;
      float w = fbm(vec2(p.x * 2.1, p.y * 2.4 - t));
      float flame = fbm(vec2(p.x * 3.0 + w * 1.1, p.y * 3.2 - t * 1.5));

      // 下端と右端から静かに立ち上がる焼赫の余燼
      float bottom = pow(1.0 - uv.y, 2.2) * smoothstep(0.38, 0.85, flame);
      float glow = smoothstep(0.55, 0.92, flame) * 0.22;

      // ごく細い縦の弾幕トレイル(アーケード縦STGの気配)
      float col_id = floor(p.x * 16.0);
      float col_f = fract(p.x * 16.0) - 0.5;
      float col_rnd = hash(vec2(col_id, 9.1));
      float trail = 0.0;
      if (col_rnd > 0.72) {
        float y_head = fract(u_time * (0.12 + col_rnd * 0.14) + col_rnd * 13.0);
        float dy = fract(y_head - uv.y);
        trail = smoothstep(0.06, 0.0, abs(col_f)) * smoothstep(0.28, 0.0, dy) * 0.16;
      }

      vec3 c1 = vec3(0.62, 0.10, 0.04);
      vec3 c2 = vec3(0.96, 0.48, 0.14);
      vec3 col = mix(c1, c2, clamp(bottom * 1.4 + trail * 2.0, 0.0, 1.0));
      float alpha = clamp(bottom * 0.42 + glow + trail, 0.0, 0.58);
      gl_FragColor = vec4(col, alpha);
    }
  `;

  function compile(gl, type, src) {
    const sh = gl.createShader(type);
    gl.shaderSource(sh, src);
    gl.compileShader(sh);
    if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) {
      gl.deleteShader(sh);
      return null;
    }
    return sh;
  }

  function createProgram(gl, fragSrc) {
    const vs = compile(gl, gl.VERTEX_SHADER, VERT);
    const fs = compile(gl, gl.FRAGMENT_SHADER, fragSrc);
    if (!vs || !fs) return null;
    const prog = gl.createProgram();
    gl.attachShader(prog, vs);
    gl.attachShader(prog, fs);
    gl.linkProgram(prog);
    if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) {
      gl.deleteProgram(prog);
      return null;
    }
    return prog;
  }

  function mountShader(host, fragSrc, opts) {
    if (!host) return null;
    const canvas = document.createElement("canvas");
    canvas.className = "fx-canvas" + (opts.cls ? " " + opts.cls : "");
    canvas.setAttribute("aria-hidden", "true");
    host.insertBefore(canvas, host.firstChild);

    const gl = canvas.getContext("webgl", { alpha: true, antialias: false, depth: false, stencil: false, powerPreference: "low-power" });
    if (!gl) { canvas.remove(); return null; }

    const prog = createProgram(gl, fragSrc);
    if (!prog) { canvas.remove(); return null; }

    const buf = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, buf);
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW);
    const locPos = gl.getAttribLocation(prog, "a_pos");
    gl.enableVertexAttribArray(locPos);
    gl.vertexAttribPointer(locPos, 2, gl.FLOAT, false, 0, 0);

    const uRes = gl.getUniformLocation(prog, "u_res");
    const uTime = gl.getUniformLocation(prog, "u_time");
    const uMouse = gl.getUniformLocation(prog, "u_mouse");
    const uMouseActive = gl.getUniformLocation(prog, "u_mouse_active");
    const uDark = gl.getUniformLocation(prog, "u_dark");

    let w = 0, h = 0;
    const scale = opts.scale || 0.55;
    const resize = () => {
      const r = host.getBoundingClientRect();
      const nw = Math.max(64, Math.floor(r.width * scale));
      const nh = Math.max(64, Math.floor(r.height * scale));
      if (nw !== w || nh !== h) {
        w = nw; h = nh;
        canvas.width = w;
        canvas.height = h;
        gl.viewport(0, 0, w, h);
      }
    };
    resize();
    if (window.ResizeObserver) new ResizeObserver(resize).observe(host);
    else addEventListener("resize", resize);

    let mx = 0.65, my = 0.5, tmx = 0.65, tmy = 0.5, active = 0, tActive = 0;
    if (opts.trackMouse) {
      host.addEventListener("pointermove", (e) => {
        const r = host.getBoundingClientRect();
        tmx = (e.clientX - r.left) / Math.max(r.width, 1);
        tmy = 1.0 - (e.clientY - r.top) / Math.max(r.height, 1);
        tActive = 1.0;
      });
      host.addEventListener("pointerleave", () => { tActive = 0.0; });
    }

    let visible = true;
    let raf = 0;
    const start = performance.now();

    const draw = (now) => {
      raf = 0;
      if (!visible || document.hidden) return;
      const t = (now - start) * 0.001;
      mx += (tmx - mx) * 0.1;
      my += (tmy - my) * 0.1;
      active += (tActive - active) * 0.06;

      gl.useProgram(prog);
      gl.clearColor(0, 0, 0, 0);
      gl.clear(gl.COLOR_BUFFER_BIT);
      if (uRes) gl.uniform2f(uRes, w, h);
      if (uTime) gl.uniform1f(uTime, reduce ? 1.5 : t);
      if (uMouse) gl.uniform2f(uMouse, mx, my);
      if (uMouseActive) gl.uniform1f(uMouseActive, active);
      if (uDark) gl.uniform1f(uDark, isDark() ? 1.0 : 0.0);
      gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);

      if (!reduce) raf = requestAnimationFrame(draw);
    };

    const kick = () => { if (!raf && visible && !document.hidden) raf = requestAnimationFrame(draw); };

    if (window.IntersectionObserver) {
      new IntersectionObserver((entries) => {
        visible = entries.some((e) => e.isIntersecting);
        if (visible) kick();
      }, { rootMargin: "120px" }).observe(host);
    }
    document.addEventListener("visibilitychange", () => { if (!document.hidden) kick(); });
    // テーマ切替時にも静止画1フレーム再描画(prefers-reduced-motion対応)
    new MutationObserver(() => {
      if (reduce) requestAnimationFrame(draw);
    }).observe(root, { attributes: true, attributeFilter: ["data-theme"] });

    kick();
    return canvas;
  }

  // 1. ヒーロー背面シェーダー
  mountShader(document.getElementById("top"), FRAG_HERO, { trackMouse: true, scale: 0.6, cls: "fx-hero" });

  // 2. 墨の帯(#about / #download)背面シェーダー
  mountShader(document.getElementById("about"), FRAG_BAND, { scale: 0.45, cls: "fx-band" });
  mountShader(document.getElementById("download"), FRAG_BAND, { scale: 0.45, cls: "fx-band" });
})();
