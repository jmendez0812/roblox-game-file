import * as THREE from "three";
import { EffectComposer } from "three/examples/jsm/postprocessing/EffectComposer.js";
import { GTAOPass } from "three/examples/jsm/postprocessing/GTAOPass.js";
import { OutputPass } from "three/examples/jsm/postprocessing/OutputPass.js";
import { RenderPass } from "three/examples/jsm/postprocessing/RenderPass.js";
import { UnrealBloomPass } from "three/examples/jsm/postprocessing/UnrealBloomPass.js";

const BACKDROPS = {
	light: { background: "#c4c7cb", ground: "#bcc0c4", platform: "#a9adb3", ring: "#7f858c", exposure: 1.0 },
	dark: { background: "#121417", ground: "#141619", platform: "#24272c", ring: "#363a41", exposure: 1.1 },
};

/**
 * Studio: renderer, image-based lighting from a procedural room, three-point lights with soft
 * shadows, a turntable, ground-contact shadow, ambient occlusion and bloom for the LEDs.
 */
export class SceneManager {
	constructor(container) {
		this.container = container;
		this.renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
		this.renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
		this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
		this.renderer.toneMappingExposure = 0.95;
		this.renderer.outputColorSpace = THREE.SRGBColorSpace;
		this.renderer.shadowMap.enabled = true;
		this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
		container.appendChild(this.renderer.domElement);

		this.scene = new THREE.Scene();
		this.camera = new THREE.PerspectiveCamera(32, 1, 0.1, 400);
		this.camera.position.set(-14, 7, -17);

		const pmrem = new THREE.PMREMGenerator(this.renderer);
		this.scene.environment = pmrem.fromScene(studioEnvironment(), 0.02).texture;
		this.scene.environmentIntensity = 1.0;
		pmrem.dispose();

		this.addLights();
		this.addStage();

		this.composer = new EffectComposer(this.renderer);
		this.composer.addPass(new RenderPass(this.scene, this.camera));
		this.gtao = new GTAOPass(this.scene, this.camera, 1, 1);
		this.gtao.blendIntensity = 0.85;
		this.gtao.updateGtaoMaterial({ radius: 0.6, distanceExponent: 1.5, thickness: 1.2, scale: 1.0, samples: 16 });
		this.composer.addPass(this.gtao);
		this.bloom = new UnrealBloomPass(new THREE.Vector2(1, 1), 0.42, 0.35, 2.2);
		this.composer.addPass(this.bloom);
		this.composer.addPass(new OutputPass());

		this.setBackdrop("light");
		this.resize();
		window.addEventListener("resize", () => this.resize());
	}

	addLights() {
		const key = new THREE.DirectionalLight("#ffffff", 1.15);
		key.position.set(9, 16, -7);
		key.castShadow = true;
		key.shadow.mapSize.set(2048, 2048);
		const c = key.shadow.camera;
		c.left = -13;
		c.right = 13;
		c.top = 13;
		c.bottom = -13;
		c.near = 1;
		c.far = 50;
		key.shadow.bias = -0.0003;
		key.shadow.normalBias = 0.03;
		key.shadow.radius = 6;
		this.scene.add(key);

		const fill = new THREE.DirectionalLight("#dfe8ff", 0.2);
		fill.position.set(-12, 7, 3);
		this.scene.add(fill);

		const rim = new THREE.DirectionalLight("#ffffff", 0.5);
		rim.position.set(-3, 9, 14);
		this.scene.add(rim);

		this.lights = { key, fill, rim };
	}

	addStage() {
		this.ground = new THREE.Mesh(
			new THREE.CircleGeometry(160, 64),
			new THREE.MeshStandardMaterial({ color: "#c9ccd0", roughness: 0.92, metalness: 0 }),
		);
		this.ground.rotation.x = -Math.PI / 2;
		this.ground.position.y = -0.14;
		this.ground.receiveShadow = true;
		this.scene.add(this.ground);

		// The turntable rotates with the car.
		this.turntable = new THREE.Group();
		this.turntable.name = "Turntable";
		this.scene.add(this.turntable);

		this.platformMat = new THREE.MeshStandardMaterial({ color: "#b9bdc2", roughness: 0.42, metalness: 0.55 });
		this.ringMat = new THREE.MeshStandardMaterial({ color: "#8f959c", roughness: 0.35, metalness: 0.75 });
		const disc = new THREE.Mesh(new THREE.CylinderGeometry(10.4, 10.4, 0.14, 96), this.platformMat);
		disc.position.y = -0.07;
		disc.receiveShadow = true;
		this.turntable.add(disc);
		const ring = new THREE.Mesh(new THREE.CylinderGeometry(11.3, 11.45, 0.1, 96, 1, true), this.ringMat);
		ring.position.y = -0.09;
		this.turntable.add(ring);
		const ringTop = new THREE.Mesh(new THREE.RingGeometry(10.42, 11.3, 96), this.ringMat);
		ringTop.rotation.x = -Math.PI / 2;
		ringTop.position.y = -0.045;
		ringTop.receiveShadow = true;
		this.turntable.add(ringTop);
		const gapMat = new THREE.MeshBasicMaterial({ color: "#5c6168" });
		for (let i = 0; i < 40; i++) {
			const a = (i / 40) * Math.PI * 2;
			const gap = new THREE.Mesh(new THREE.PlaneGeometry(0.03, 0.88), gapMat);
			gap.rotation.x = -Math.PI / 2;
			gap.rotation.z = -a;
			gap.position.set(Math.sin(a) * 10.86, -0.043, Math.cos(a) * 10.86);
			this.turntable.add(gap);
		}

	}

	setBackdrop(id) {
		const b = BACKDROPS[id] ?? BACKDROPS.light;
		this.backdrop = id;
		this.scene.background = new THREE.Color(b.background);
		this.scene.fog = new THREE.Fog(b.background, 45, 140);
		this.ground.material.color.set(b.ground);
		this.platformMat.color.set(b.platform);
		this.ringMat.color.set(b.ring);
		this.renderer.toneMappingExposure = b.exposure;
	}

	setEffects({ ao, bloom }) {
		this.gtao.enabled = ao;
		this.bloom.enabled = bloom;
	}

	resize() {
		const w = this.container.clientWidth || window.innerWidth;
		const h = this.container.clientHeight || window.innerHeight;
		this.camera.aspect = w / h;
		this.camera.updateProjectionMatrix();
		this.renderer.setSize(w, h);
		this.composer.setSize(w, h);
	}

	render() {
		this.composer.render();
	}
}

/**
 * The reflection environment: a dim grey room with large softboxes overhead and strip lights at
 * the sides and back. Dark surroundings with bright panels give car paint and glass their contrast;
 * an evenly bright room makes everything look white.
 */
function studioEnvironment() {
	const env = new THREE.Scene();
	const room = new THREE.Mesh(
		new THREE.BoxGeometry(80, 30, 80),
		new THREE.MeshBasicMaterial({ color: new THREE.Color(0.055, 0.058, 0.065), side: THREE.BackSide }),
	);
	room.position.y = 13;
	env.add(room);
	const floor = new THREE.Mesh(
		new THREE.PlaneGeometry(80, 80),
		new THREE.MeshBasicMaterial({ color: new THREE.Color(0.16, 0.165, 0.175) }),
	);
	floor.rotation.x = -Math.PI / 2;
	floor.position.y = -1.9;
	env.add(floor);
	const panel = (w, h, intensity, pos, look) => {
		const m = new THREE.Mesh(
			new THREE.PlaneGeometry(w, h),
			new THREE.MeshBasicMaterial({ color: new THREE.Color(intensity, intensity, intensity * 1.02), side: THREE.DoubleSide }),
		);
		m.position.set(...pos);
		m.lookAt(...look);
		env.add(m);
	};
	// Overhead softbox, long along the car, plus two smaller ones.
	panel(10, 26, 5.5, [0, 26, 0], [0, 0, 0]);
	panel(6, 6, 3.0, [-16, 22, -14], [0, 0, 0]);
	panel(6, 6, 2.2, [16, 20, 12], [0, 0, 0]);
	// Tall side strips for the long highlight down the flanks.
	panel(36, 3, 2.6, [-30, 7, 0], [0, 7, 0]);
	panel(36, 3, 2.0, [30, 7, 0], [0, 7, 0]);
	// Back and front kickers.
	panel(14, 4, 1.6, [0, 9, 32], [0, 2, 0]);
	panel(14, 4, 1.2, [0, 9, -32], [0, 2, 0]);
	// A faint warm bounce off the floor.
	panel(30, 30, 0.35, [0, -1.8, 0], [0, 10, 0]);
	return env;
}
