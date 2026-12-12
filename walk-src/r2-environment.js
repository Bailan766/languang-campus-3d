import * as THREE from 'three';

const LIGHTING_PRESETS = {
  morning: {
    label: '上午晴空',
    elevation: 44,
    azimuth: -135,
    skyTop: 0x6ea8df,
    skyHorizon: 0xdcebf6,
    skyGround: 0xc2ccd1,
    sunHalo: 0xfff6dc,
    sunColor: 0xfff3dc,
    sunIntensity: 2.35,
    hemiSky: 0xdbeeff,
    hemiGround: 0x9aa69b,
    hemiIntensity: 1.22,
    fogColor: 0xdce8f0,
    fogDensity: 0.00058,
    exposure: 0.96,
  },
  noon: {
    label: '正午明朗',
    elevation: 64,
    azimuth: -165,
    skyTop: 0x5d9ee0,
    skyHorizon: 0xe2eff7,
    skyGround: 0xc6cfd4,
    sunHalo: 0xfffdf2,
    sunColor: 0xfffaf0,
    sunIntensity: 2.55,
    hemiSky: 0xe6f2ff,
    hemiGround: 0xa6aea8,
    hemiIntensity: 1.28,
    fogColor: 0xe3edf4,
    fogDensity: 0.00048,
    exposure: 0.92,
  },
  dusk: {
    label: '金色黄昏',
    elevation: 15,
    azimuth: -82,
    skyTop: 0x4d6b99,
    skyHorizon: 0xf2be91,
    skyGround: 0x9e887a,
    sunHalo: 0xffd79e,
    sunColor: 0xffc68a,
    sunIntensity: 2.15,
    hemiSky: 0xffd7b5,
    hemiGround: 0x6f737d,
    hemiIntensity: 0.92,
    fogColor: 0xe6cbb8,
    fogDensity: 0.00072,
    exposure: 0.98,
  },
};

// Ultra-lightweight analytic gradient sky dome (15x faster per-pixel than full Rayleigh/Mie THREE.Sky)
function createFastSkyDome() {
  const uniforms = {
    uTopColor: { value: new THREE.Color(0x6ea8df) },
    uHorizonColor: { value: new THREE.Color(0xdcebf6) },
    uGroundColor: { value: new THREE.Color(0xc2ccd1) },
    uSunColor: { value: new THREE.Color(0xfff6dc) },
    uSunDir: { value: new THREE.Vector3(-0.45, 0.72, 0.45).normalize() },
  };
  const mat = new THREE.ShaderMaterial({
    uniforms,
    side: THREE.BackSide,
    depthWrite: false,
    fog: false,
    vertexShader: `
      varying vec3 vDir;
      void main() {
        vDir = normalize(position);
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: `
      uniform vec3 uTopColor;
      uniform vec3 uHorizonColor;
      uniform vec3 uGroundColor;
      uniform vec3 uSunColor;
      uniform vec3 uSunDir;
      varying vec3 vDir;
      void main() {
        vec3 d = normalize(vDir);
        float h = d.y;
        vec3 col = h >= 0.0
          ? mix(uHorizonColor, uTopColor, pow(clamp(h, 0.0, 1.0), 0.55))
          : mix(uHorizonColor, uGroundColor, clamp(-h * 3.0, 0.0, 1.0));
        float sunAmt = max(dot(d, uSunDir), 0.0);
        col += uSunColor * (pow(sunAmt, 36.0) * 0.28 + pow(sunAmt, 320.0) * 0.75);
        gl_FragColor = vec4(col, 1.0);
      }
    `,
  });
  const mesh = new THREE.Mesh(new THREE.SphereGeometry(2600, 20, 12), mat);
  mesh.frustumCulled = false;
  return { mesh, uniforms };
}

export class R2Environment {
  constructor(scene, renderer) {
    this.scene = scene;
    this.renderer = renderer;
    this.quality = 'standard';
    this.timePreset = 'morning';
    this.sunDir = new THREE.Vector3(-0.45, 0.72, 0.45).normalize();
    this.shadowExtent = 64;
    this.baseDpr = 1.0;
    this._lastShadowX = Infinity;
    this._lastShadowZ = Infinity;
    this._lastFly = false;

    const skyDome = createFastSkyDome();
    this.sky = skyDome.mesh;
    this.skyUniforms = skyDome.uniforms;
    scene.add(this.sky);

    this.hemi = new THREE.HemisphereLight(0xdbeeff, 0x9aa69b, 1.22);
    scene.add(this.hemi);

    this.sun = new THREE.DirectionalLight(0xfff3dc, 2.35);
    this.sun.castShadow = true;
    this.sun.shadow.bias = -0.0004;
    this.sun.shadow.normalBias = 0.07;
    scene.add(this.sun);
    scene.add(this.sun.target);

    this.fog = new THREE.FogExp2(0xdce8f0, 0.00058);
    scene.fog = this.fog;

    renderer.toneMapping = THREE.ACESFilmicToneMapping;
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = THREE.PCFShadowMap;
    renderer.shadowMap.autoUpdate = false;
    renderer.shadowMap.needsUpdate = true;

    this.setQuality('standard');
    this.setTimePreset('morning');
  }

  setTimePreset(name) {
    const preset = LIGHTING_PRESETS[name] || LIGHTING_PRESETS.morning;
    this.timePreset = name;

    const phi = THREE.MathUtils.degToRad(90 - preset.elevation);
    const theta = THREE.MathUtils.degToRad(preset.azimuth);
    this.sunDir.setFromSphericalCoords(1, phi, theta).normalize();

    this.skyUniforms.uTopColor.value.setHex(preset.skyTop);
    this.skyUniforms.uHorizonColor.value.setHex(preset.skyHorizon);
    this.skyUniforms.uGroundColor.value.setHex(preset.skyGround);
    this.skyUniforms.uSunColor.value.setHex(preset.sunHalo);
    this.skyUniforms.uSunDir.value.copy(this.sunDir);

    this.sun.color.setHex(preset.sunColor);
    this.sun.intensity = preset.sunIntensity;
    this.hemi.color.setHex(preset.hemiSky);
    this.hemi.groundColor.setHex(preset.hemiGround);
    this.hemi.intensity = preset.hemiIntensity;
    this.fog.color.setHex(preset.fogColor);
    this.fog.density = preset.fogDensity;
    this.renderer.toneMappingExposure = preset.exposure;
    this.invalidateShadows();
  }

  setQuality(q) {
    this.quality = q;
    const dpr = window.devicePixelRatio || 1;
    if (q === 'low') {
      this.baseDpr = Math.min(0.85, dpr);
      this.renderer.setPixelRatio(this.baseDpr);
      this.sun.castShadow = false;
      this.renderer.shadowMap.enabled = false;
    } else if (q === 'ultra') {
      // Dedicated GPU (NVIDIA/AMD) Ultra High-Precision mode: native crisp DPR + 2048 on-demand shadows
      this.baseDpr = Math.min(2.0, dpr);
      this.renderer.setPixelRatio(this.baseDpr);
      this.sun.castShadow = true;
      this.renderer.shadowMap.enabled = true;
      this.shadowExtent = 86;
      this._resizeShadowMap(2048);
    } else if (q === 'high') {
      this.baseDpr = Math.min(1.5, dpr);
      this.renderer.setPixelRatio(this.baseDpr);
      this.sun.castShadow = true;
      this.renderer.shadowMap.enabled = true;
      this.shadowExtent = 78;
      this._resizeShadowMap(1536);
    } else {
      this.baseDpr = Math.min(1.0, dpr);
      this.renderer.setPixelRatio(this.baseDpr);
      this.sun.castShadow = true;
      this.renderer.shadowMap.enabled = true;
      this.shadowExtent = 64;
      this._resizeShadowMap(1024);
    }
    this.invalidateShadows();
  }

  invalidateShadows() {
    this._lastShadowX = Infinity;
    this._lastShadowZ = Infinity;
    if (this.sun.castShadow) {
      this.renderer.shadowMap.needsUpdate = true;
    }
  }

  _resizeShadowMap(size) {
    const cam = this.sun.shadow.camera;
    const ext = this.shadowExtent;
    cam.left = -ext;
    cam.right = ext;
    cam.top = ext;
    cam.bottom = -ext;
    cam.near = 5;
    cam.far = 420;
    cam.updateProjectionMatrix();

    if (this.sun.shadow.mapSize.x !== size) {
      this.sun.shadow.mapSize.set(size, size);
      if (this.sun.shadow.map) {
        this.sun.shadow.map.dispose();
        this.sun.shadow.map = null;
      }
    }
  }

  updateForFocus(focusPos, isFlyMode = false, force = false) {
    // Keep lightweight sky dome centered on camera
    this.sky.position.set(focusPos.x, 0, focusPos.z);

    if (!this.sun.castShadow) return;
    const moved = Math.hypot(focusPos.x - this._lastShadowX, focusPos.z - this._lastShadowZ);
    if (!force && isFlyMode === this._lastFly && moved < 12) return;

    this._lastShadowX = focusPos.x;
    this._lastShadowZ = focusPos.z;
    this._lastFly = isFlyMode;

    const ext = isFlyMode ? Math.max(this.shadowExtent * 2.4, 175) : this.shadowExtent;
    const cam = this.sun.shadow.camera;
    if (Math.abs(cam.right - ext) > 1) {
      cam.left = -ext;
      cam.right = ext;
      cam.top = ext;
      cam.bottom = -ext;
      cam.far = isFlyMode ? 760 : 420;
      cam.updateProjectionMatrix();
    }

    const snap = (ext * 2) / this.sun.shadow.mapSize.x * 2;
    const tx = Math.round(focusPos.x / snap) * snap;
    const tz = Math.round(focusPos.z / snap) * snap;

    this.sun.target.position.set(tx, 0, tz);
    this.sun.position.set(
      tx + this.sunDir.x * 190,
      Math.max(40, this.sunDir.y * 190),
      tz + this.sunDir.z * 190
    );
    this.sun.target.updateMatrixWorld();
    this.renderer.shadowMap.needsUpdate = true;
  }
}
