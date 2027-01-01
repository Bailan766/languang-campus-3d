import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';

const $ = selector => document.querySelector(selector);
const canvas = $('#stage');
const notice = $('#notice');
const buttons = Array.from(document.querySelectorAll('button'));
const modes = document.querySelectorAll('[data-mode]');
const angles = document.querySelectorAll('[data-angle]');
const looks = document.querySelectorAll('[data-look]');
const spin = $('#spin');
const rad = THREE.MathUtils.degToRad;
const deg = THREE.MathUtils.radToDeg;
const clamp = THREE.MathUtils.clamp;
const press = (button, on) => button.setAttribute('aria-pressed', String(on));
buttons.forEach(b => { b.disabled = true; });

// A separate texture keeps the seamless backdrop inside the PNG, without UI overlays.
function backdrop() {
  const image = document.createElement('canvas');
  image.width = image.height = 1024;
  const ctx = image.getContext('2d');
  const wash = ctx.createLinearGradient(100, 0, 780, 1024);
  wash.addColorStop(0, '#d2d6df');
  wash.addColorStop(0.58, '#dee0e4');
  wash.addColorStop(1, '#c7cdd7');
  ctx.fillStyle = wash;
  ctx.fillRect(0, 0, 1024, 1024);
  const light = ctx.createRadialGradient(440, 395, 50, 440, 395, 720);
  light.addColorStop(0, 'rgba(255,248,237,.78)');
  light.addColorStop(1, 'rgba(255,248,237,0)');
  ctx.fillStyle = light;
  ctx.fillRect(0, 0, 1024, 1024);
  const texture = new THREE.CanvasTexture(image);
  texture.colorSpace = THREE.SRGBColorSpace;
  return texture;
}

async function embeddedModel() {
  const manager = new THREE.LoadingManager();
  manager.setURLModifier(url => {
    if (!/^(blob:|data:)/i.test(url)) throw new Error('只支持内嵌模型资源');
    return url;
  });
  const bytes = Uint8Array.fromBase64 ? Uint8Array.fromBase64(window.MODEL) : decode(window.MODEL);
  delete window.MODEL;
  const gltf = await new Promise((resolve, reject) => {
    new GLTFLoader(manager).parse(bytes.buffer, '', resolve, reject);
  });
  return gltf.scene;
}

function decode(data) {
  const binary = atob(data);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < bytes.length; ++i) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

function clayVariant(source) {
  const clay = new THREE.MeshStandardMaterial({
    color: 0xe3ddd4, roughness: .83, metalness: 0,
    side: source.side, transparent: source.transparent, opacity: source.opacity,
    alphaTest: source.alphaTest, alphaMap: source.alphaMap || null,
    alphaToCoverage: source.alphaToCoverage, depthWrite: source.depthWrite,
    depthTest: source.depthTest, polygonOffset: source.polygonOffset,
    polygonOffsetFactor: source.polygonOffsetFactor, polygonOffsetUnits: source.polygonOffsetUnits,
    vertexColors: source.vertexColors,
    map: (source.transparent || source.alphaTest > 0) ? source.map || null : null
  });
  // Preserve coverage from both RGBA hair cards and vertex alpha; only remove RGB.
  clay.onBeforeCompile = shader => {
    shader.fragmentShader = shader.fragmentShader.replace('#include <color_fragment>',
      '#include <color_fragment>\n diffuseColor.rgb = diffuse;');
  };
  return clay;
}

async function start() {
  const renderer = new THREE.WebGLRenderer({canvas, antialias: true, preserveDrawingBuffer: true});
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.NoToneMapping;
  const scene = new THREE.Scene();
  scene.background = backdrop();
  const model = await embeddedModel();
  scene.add(model);
  model.updateMatrixWorld(true);
  const size = new THREE.Box3().setFromObject(model).getSize(new THREE.Vector3());
  const frames = {
    // center Y, frame height, minimum visible width (metres)
    face: [1.487, .304, .22], portrait: [1.407, .52, .31],
    half: [1.203, .94, .53], full: [.81, 1.79, Math.max(.65, 1.07 * Math.hypot(size.x, size.z))]
  };
  let mode = 'portrait';
  let look = 'source';
  const variants = [];
  const clayCache = new Map();
  function clayFor(material) {
    if (!clayCache.has(material)) clayCache.set(material, clayVariant(material));
    return clayCache.get(material);
  }
  model.traverse(obj => {
    if (!obj.isMesh) return;
    const source = obj.material;
    variants.push({obj, source, clay: Array.isArray(source) ? source.map(clayFor) : clayFor(source)});
  });

  // Orthographic zoom changes only the frustum, never camera distance or the clip planes.
  const camera = new THREE.OrthographicCamera(-1, 1, 1, -1, .01, 12);
  const radius = 3;
  camera.position.set(0, 1.407, radius);
  scene.add(camera);
  scene.add(new THREE.HemisphereLight(0xfffaf6, 0xbcc2d0, 1.42));
  // Keep the light rig relative to the camera for consistent turntable comparisons.
  function softbox(color, intensity, x, y, z) {
    const light = new THREE.DirectionalLight(color, intensity);
    light.position.set(x, y, z);
    camera.add(light, light.target);
  }
  softbox(0xfff8f0, 1.86, -3.5, 4, 5.2);
  softbox(0xe3ecff, .65, 4.5, 1.4, 3.7);
  softbox(0xfff5e9, 1.4, 3.2, 4, -4.7);

  const controls = new OrbitControls(camera, canvas);
  controls.enablePan = false;
  controls.enableDamping = false;
  controls.rotateSpeed = .65;
  controls.zoomSpeed = .85;
  controls.minPolarAngle = rad(15);
  controls.maxPolarAngle = rad(165);
  controls.autoRotateSpeed = 1.8;
  let aspect = 1;
  let currentButton = null;
  function render() {
    const yaw = deg(controls.getAzimuthalAngle());
    const level = Math.abs(deg(controls.getPolarAngle()) - 90) < .5;
    const active = level && Array.from(angles).find(b => Math.abs((yaw - Number(b.dataset.angle) + 540) % 360 - 180) < .5);
    if (currentButton !== active) {
      angles.forEach(b => press(b, b === active));
      currentButton = active;
    }
    renderer.render(scene, camera);
  }
  function project() {
    const [, height, minWidth] = frames[mode];
    const h = Math.max(height, minWidth / aspect);
    camera.top = h / 2;
    camera.bottom = -camera.top;
    camera.right = h * aspect / 2;
    camera.left = -camera.right;
    controls.minZoom = Math.min(.95, h / 3);
    controls.maxZoom = Math.max(1, h / .075);
    camera.zoom = clamp(camera.zoom, controls.minZoom, controls.maxZoom);
    camera.updateProjectionMatrix();
  }
  function resize() {
    const width = Math.max(1, canvas.parentElement.clientWidth);
    const height = Math.max(1, canvas.parentElement.clientHeight);
    aspect = width / height;
    const dpr = Math.min(window.devicePixelRatio || 1, 2, 4096 / Math.max(width, height));
    renderer.setPixelRatio(dpr);
    renderer.setSize(width, height, false);
    project();
    render();
  }

  let frameId = 0;
  let previous = 0;
  function animate(now) {
    controls.update(Math.min(.08, (now - previous) / 1000));
    previous = now;
    frameId = requestAnimationFrame(animate);
  }
  function rotate(on) {
    if (controls.autoRotate === on) return;
    cancelAnimationFrame(frameId);
    controls.autoRotate = on;
    press(spin, on);
    $('#spinLabel').innerHTML = on ? '暂停' : '<span class="auto-prefix">自动</span>旋转';
    if (on) {
      previous = performance.now();
      frameId = requestAnimationFrame(animate);
    }
  }
  function position(yaw, polar = Math.PI / 2) {
    controls.target.set(0, frames[mode][0], 0);
    camera.position.setFromSphericalCoords(radius, polar, yaw).add(controls.target);
    controls.update();
    render();
  }
  function view(degrees = 0, next = 'portrait') {
    if (!Object.hasOwn(frames, next) || !Number.isFinite(degrees)) throw new RangeError('请指定有效的角度和取景模式');
    rotate(false);
    mode = next;
    modes.forEach(b => press(b, b.dataset.mode === mode));
    camera.zoom = 1;
    project();
    position(rad(degrees));
  }
  modes.forEach(b => b.onclick = () => view(deg(controls.getAzimuthalAngle()), b.dataset.mode));
  angles.forEach(b => b.onclick = () => {
    rotate(false);
    position(rad(Number(b.dataset.angle)));
  });
  looks.forEach(b => b.onclick = () => {
    look = b.dataset.look;
    looks.forEach(item => press(item, item === b));
    variants.forEach(item => { item.obj.material = item[look]; });
    render();
  });
  spin.onclick = () => rotate(!controls.autoRotate);
  $('#reset').onclick = () => view();
  $('#save').onclick = () => {
    render();
    const name = `课间-${mode}-${Math.round(deg(controls.getAzimuthalAngle()))}°-${look}.png`;
    canvas.toBlob(blob => {
      if (!blob) return;
      const a = document.createElement('a');
      a.href = URL.createObjectURL(blob);
      a.download = name;
      document.body.append(a);
      a.click();
      a.remove();
      setTimeout(() => URL.revokeObjectURL(a.href), 30000);
    }, 'image/png');
  };
  canvas.addEventListener('keydown', e => {
    if (e.ctrlKey || e.metaKey || e.altKey) return;
    let yaw = controls.getAzimuthalAngle();
    let polar = controls.getPolarAngle();
    switch (e.key) {
      case 'ArrowLeft': yaw -= rad(5); break;
      case 'ArrowRight': yaw += rad(5); break;
      case 'ArrowUp': polar -= rad(5); break;
      case 'ArrowDown': polar += rad(5); break;
      case '+': case '=': camera.zoom *= 1.12; break;
      case '-': camera.zoom /= 1.12; break;
      default: return;
    }
    e.preventDefault();
    rotate(false);
    project();
    position(yaw, polar);
  });
  controls.addEventListener('start', () => rotate(false));
  resize();
  view();
  controls.addEventListener('change', render);
  new ResizeObserver(resize).observe(canvas.parentElement);
  window.addEventListener('resize', resize);
  buttons.forEach(b => { b.disabled = false; });
  notice.hidden = true;
  function inspect(pass) {
    if (!['albedo', 'normalOff'].includes(pass)) throw new RangeError(pass);
    const convert = m => {
      if (pass === 'albedo') return new THREE.MeshBasicMaterial({color:m.color, map:m.map, alphaTest:m.alphaTest, transparent:m.transparent, opacity:m.opacity, side:m.side});
      const copy = m.clone();
      copy.normalMap = null;
      return copy;
    };
    for (const {obj,source} of variants) obj.material = Array.isArray(source) ? source.map(convert) : convert(source);
    render();
  }
  window.studio = {view, canvas, model, inspect};
}

start().catch(error => {
  console.error(error);
  notice.textContent = '无法显示模型。请确认文件完整，并使用支持 WebGL 2 的浏览器打开。';
});
