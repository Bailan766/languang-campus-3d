import * as THREE from 'three';

// Articulated 3D 蓝光中学 student avatar wearing the authentic campus uniform observed in all 82 real photos:
// Navy-blue sport jacket, crisp white back/shoulder yoke with "LGZX" print, golden-yellow sleeve/shoulder stripe,
// dark athletic trousers, white-sole sneakers, backpack, and smooth Idle/Walk/Run/Jump/Fly limb animation.

function createBackPrintTexture() {
  const c = document.createElement('canvas');
  c.width = 256;
  c.height = 256;
  const ctx = c.getContext('2d');
  // Navy base
  ctx.fillStyle = '#1b2842';
  ctx.fillRect(0, 0, 256, 256);
  // Crisp white upper V-yoke (matches photo 572 & 589 exactly!)
  ctx.fillStyle = '#f2f5f8';
  ctx.beginPath();
  ctx.moveTo(0, 0);
  ctx.lineTo(256, 0);
  ctx.lineTo(256, 82);
  ctx.lineTo(128, 128);
  ctx.lineTo(0, 82);
  ctx.closePath();
  ctx.fill();
  // Golden-yellow accent stripes along shoulder edges
  ctx.fillStyle = '#ebb42c';
  ctx.fillRect(0, 0, 22, 86);
  ctx.fillRect(234, 0, 22, 86);
  // "LGZX" back emblem print
  ctx.fillStyle = '#485d7a';
  ctx.font = 'bold 34px "Arial", sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText('LGZX', 128, 56);
  ctx.font = '12px "Microsoft YaHei", sans-serif';
  ctx.fillText('蓝光中学', 128, 86);

  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function createContactShadowTexture() {
  const c = document.createElement('canvas');
  c.width = 128;
  c.height = 128;
  const ctx = c.getContext('2d');
  const g = ctx.createRadialGradient(64, 64, 8, 64, 64, 62);
  g.addColorStop(0, 'rgba(10, 18, 28, 0.42)');
  g.addColorStop(0.6, 'rgba(10, 18, 28, 0.16)');
  g.addColorStop(1, 'rgba(10, 18, 28, 0.0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 128, 128);
  const tex = new THREE.CanvasTexture(c);
  return tex;
}

export class R2StudentAvatar {
  constructor(scene) {
    this.root = new THREE.Group();
    this.root.name = 'LanguangStudentAvatar';
    this.body = new THREE.Group();
    this.root.add(this.body);

    this.facingYaw = 0;
    this.stridePhase = 0;
    this.visible = false;
    this.root.visible = false;

    const skinMat = new THREE.MeshStandardMaterial({ color: '#f2ccb0', roughness: 0.65 });
    const hairMat = new THREE.MeshStandardMaterial({ color: '#1b1c22', roughness: 0.72 });
    const navyMat = new THREE.MeshStandardMaterial({ color: '#1b2842', roughness: 0.76 });
    const whiteMat = new THREE.MeshStandardMaterial({ color: '#eef2f6', roughness: 0.72 });
    const goldMat = new THREE.MeshStandardMaterial({ color: '#ebb42c', roughness: 0.62 });
    const pantsMat = new THREE.MeshStandardMaterial({ color: '#172033', roughness: 0.84 });
    const shoeMat = new THREE.MeshStandardMaterial({ color: '#242933', roughness: 0.68 });
    const bagMat = new THREE.MeshStandardMaterial({ color: '#252a34', roughness: 0.78 });
    const backTex = createBackPrintTexture();
    const jacketBackMat = new THREE.MeshStandardMaterial({ map: backTex, roughness: 0.76 });

    // Ground contact shadow disc (zero dynamic shadow-map re-render cost!)
    this.shadowDisc = new THREE.Mesh(
      new THREE.PlaneGeometry(1.15, 1.15),
      new THREE.MeshBasicMaterial({
        map: createContactShadowTexture(),
        transparent: true,
        depthWrite: false,
      })
    );
    this.shadowDisc.rotation.x = -Math.PI / 2;
    this.shadowDisc.position.y = 0.03;
    this.root.add(this.shadowDisc);

    // Pelvis / Hips (y = 0.88m)
    this.hips = new THREE.Group();
    this.hips.position.y = 0.88;
    this.body.add(this.hips);

    const pelvis = new THREE.Mesh(new THREE.BoxGeometry(0.32, 0.14, 0.21), pantsMat);
    this.hips.add(pelvis);

    // Torso (school uniform jacket: navy + white shoulder yoke + LGZX back)
    this.torso = new THREE.Group();
    this.torso.position.y = 0.07;
    this.hips.add(this.torso);

    const torsoGeo = new THREE.BoxGeometry(0.38, 0.48, 0.22);
    const torsoMesh = new THREE.Mesh(torsoGeo, [
      navyMat, navyMat, whiteMat, navyMat,
      navyMat,       // -Z front (wait: in Three.js +Z is back when facing -Z!)
      jacketBackMat, // +Z back facing third-person camera!
    ]);
    // Fix face index: BoxGeometry materials are [+X, -X, +Y, -Y, +Z, -Z]
    // Forward direction of character is -Z, so +Z is the character's BACK!
    torsoMesh.material = [navyMat, navyMat, whiteMat, navyMat, jacketBackMat, navyMat];
    torsoMesh.position.y = 0.24;
    this.torso.add(torsoMesh);

    // White collar & zipper front strip
    const collar = new THREE.Mesh(new THREE.CylinderGeometry(0.085, 0.105, 0.07, 12), navyMat);
    collar.position.y = 0.50;
    this.torso.add(collar);
    const frontStripe = new THREE.Mesh(new THREE.BoxGeometry(0.382, 0.14, 0.02), whiteMat);
    frontStripe.position.set(0, 0.40, -0.105);
    this.torso.add(frontStripe);

    // Stylish student backpack on back (+Z), slightly lowered so "LGZX" white yoke remains visible!
    const pack = new THREE.Mesh(new THREE.BoxGeometry(0.27, 0.34, 0.13), bagMat);
    pack.position.set(0, 0.20, 0.165);
    const packPocket = new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.14, 0.04), whiteMat);
    packPocket.position.set(0, 0.11, 0.235);
    this.torso.add(pack, packPocket);

    // Head & Hair (y = 0.56 above torso base -> eye height ~1.62m, top ~1.74m)
    this.head = new THREE.Group();
    this.head.position.y = 0.54;
    this.torso.add(this.head);

    const neck = new THREE.Mesh(new THREE.CylinderGeometry(0.052, 0.058, 0.09, 10), skinMat);
    neck.position.y = 0.03;
    const cranium = new THREE.Mesh(new THREE.SphereGeometry(0.115, 16, 14), skinMat);
    cranium.position.y = 0.145;
    cranium.scale.set(0.95, 1.06, 1.0);
    const hairCap = new THREE.Mesh(new THREE.SphereGeometry(0.123, 16, 12, 0, Math.PI * 2, 0, Math.PI * 0.64), hairMat);
    hairCap.position.set(0, 0.158, 0.01);
    hairCap.rotation.x = -0.18;
    const hairBack = new THREE.Mesh(new THREE.BoxGeometry(0.21, 0.14, 0.11), hairMat);
    hairBack.position.set(0, 0.11, 0.068);
    this.head.add(neck, cranium, hairCap, hairBack);

    // Arms (with white upper sleeve + golden-yellow accent band + navy cuff!)
    const buildArm = (side) => {
      const shoulder = new THREE.Group();
      shoulder.position.set(side * 0.235, 0.44, 0);
      this.torso.add(shoulder);

      const upperYoke = new THREE.Mesh(new THREE.BoxGeometry(0.105, 0.12, 0.11), whiteMat);
      upperYoke.position.y = -0.05;
      const goldBand = new THREE.Mesh(new THREE.BoxGeometry(0.108, 0.045, 0.113), goldMat);
      goldBand.position.y = -0.125;
      const lowerSleeve = new THREE.Mesh(new THREE.BoxGeometry(0.096, 0.28, 0.10), navyMat);
      lowerSleeve.position.y = -0.28;
      const hand = new THREE.Mesh(new THREE.SphereGeometry(0.045, 10, 8), skinMat);
      hand.position.y = -0.45;
      shoulder.add(upperYoke, goldBand, lowerSleeve, hand);
      return shoulder;
    };
    this.leftArm = buildArm(-1);
    this.rightArm = buildArm(1);

    // Legs (dark athletic trousers + white-sole campus sneakers)
    const buildLeg = (side) => {
      const hip = new THREE.Group();
      hip.position.set(side * 0.10, -0.04, 0);
      this.hips.add(hip);

      const thigh = new THREE.Mesh(new THREE.BoxGeometry(0.135, 0.42, 0.145), pantsMat);
      thigh.position.y = -0.21;
      hip.add(thigh);

      const knee = new THREE.Group();
      knee.position.y = -0.42;
      hip.add(knee);

      const shin = new THREE.Mesh(new THREE.BoxGeometry(0.115, 0.38, 0.125), pantsMat);
      shin.position.y = -0.19;
      const shoe = new THREE.Mesh(new THREE.BoxGeometry(0.115, 0.075, 0.22), shoeMat);
      shoe.position.set(0, -0.39, -0.035);
      const sole = new THREE.Mesh(new THREE.BoxGeometry(0.12, 0.028, 0.23), whiteMat);
      sole.position.set(0, -0.425, -0.035);
      knee.add(shin, shoe, sole);
      return { hip, knee };
    };
    this.leftLeg = buildLeg(-1);
    this.rightLeg = buildLeg(1);

    scene.add(this.root);
  }

  setVisible(flag) {
    this.visible = flag;
    this.root.visible = flag;
  }

  update(dt, { pos, targetYaw, speed, isSprinting, onGround, isFlyMode }) {
    if (!this.visible) return;

    this.root.position.set(pos.x, isFlyMode ? pos.y - 1.5 : pos.y, pos.z);
    this.shadowDisc.visible = !isFlyMode && onGround;

    // Smoothly turn character toward movement or camera heading
    let diff = targetYaw - this.facingYaw;
    while (diff > Math.PI) diff -= Math.PI * 2;
    while (diff < -Math.PI) diff += Math.PI * 2;
    this.facingYaw += diff * Math.min(1, dt * 12);
    this.body.rotation.y = this.facingYaw;

    const now = performance.now() * 0.001;

    if (isFlyMode) {
      // Relaxed aerial glide pose
      this.hips.position.y = 0.88 + Math.sin(now * 2.5) * 0.05;
      this.torso.rotation.x = 0.22;
      this.leftArm.rotation.x = -0.35;
      this.rightArm.rotation.x = -0.35;
      this.leftArm.rotation.z = 0.22;
      this.rightArm.rotation.z = -0.22;
      this.leftLeg.hip.rotation.x = -0.18;
      this.rightLeg.hip.rotation.x = 0.12;
      this.leftLeg.knee.rotation.x = 0.35;
      this.rightLeg.knee.rotation.x = 0.25;
      return;
    }

    if (!onGround) {
      // Mid-air jump pose
      this.hips.position.y = 0.90;
      this.torso.rotation.x = 0.08;
      this.leftArm.rotation.x = -0.65;
      this.rightArm.rotation.x = -0.65;
      this.leftArm.rotation.z = 0.15;
      this.rightArm.rotation.z = -0.15;
      this.leftLeg.hip.rotation.x = 0.45;
      this.rightLeg.hip.rotation.x = -0.25;
      this.leftLeg.knee.rotation.x = 0.55;
      this.rightLeg.knee.rotation.x = 0.40;
      return;
    }

    this.leftArm.rotation.z = 0.04;
    this.rightArm.rotation.z = -0.04;

    if (speed > 0.15) {
      const freq = isSprinting ? 11.8 : 7.8;
      const amp = isSprinting ? 0.82 : 0.48;
      this.stridePhase += dt * freq;
      const s = Math.sin(this.stridePhase);
      const c = Math.cos(this.stridePhase);

      this.hips.position.y = 0.88 + Math.abs(c) * (isSprinting ? 0.055 : 0.028);
      this.torso.rotation.x = isSprinting ? 0.14 : 0.05;
      this.torso.rotation.y = s * 0.08;

      this.leftLeg.hip.rotation.x = s * amp;
      this.rightLeg.hip.rotation.x = -s * amp;
      this.leftLeg.knee.rotation.x = Math.max(0, -c * amp * 1.1);
      this.rightLeg.knee.rotation.x = Math.max(0, c * amp * 1.1);

      this.leftArm.rotation.x = -s * amp * 0.85;
      this.rightArm.rotation.x = s * amp * 0.85;
    } else {
      // Natural idle breathing
      const breath = Math.sin(now * 2.2);
      this.hips.position.y = 0.88 + breath * 0.008;
      this.torso.rotation.x = 0;
      this.torso.rotation.y = 0;
      const damp = Math.min(1, dt * 10);
      this.leftLeg.hip.rotation.x *= (1 - damp);
      this.rightLeg.hip.rotation.x *= (1 - damp);
      this.leftLeg.knee.rotation.x *= (1 - damp);
      this.rightLeg.knee.rotation.x *= (1 - damp);
      this.leftArm.rotation.x *= (1 - damp);
      this.rightArm.rotation.x *= (1 - damp);
    }
  }
}
