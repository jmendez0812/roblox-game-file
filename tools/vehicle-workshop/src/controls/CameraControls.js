import * as THREE from "three";
import { OrbitControls } from "three/examples/jsm/controls/OrbitControls.js";

/**
 * Orbit camera (left-drag rotate, wheel zoom, right-drag pan), preset views and the turntable.
 * View directions are in the car's own frame (nose -Z, right side +X), so "Front" still means
 * the front of the car while the turntable is turned.
 */
const VIEWS = {
	reset: { dir: [-0.72, 0.34, -0.86], dist: 26, fit: 9.6 },
	front: { dir: [0, 0.16, -1], dist: 20, fit: 5.2 },
	rear: { dir: [0, 0.2, 1], dist: 20, fit: 5.2 },
	left: { dir: [-1, 0.1, 0], dist: 26, fit: 9.6 },
	right: { dir: [1, 0.1, 0], dist: 26, fit: 9.6 },
	top: { dir: [0, 1, 0.0001], dist: 30, fit: 10.6 },
};
const TARGET = new THREE.Vector3(0, 1.8, 0);

export class CameraControls {
	constructor(camera, dom, turntable) {
		this.camera = camera;
		this.turntable = turntable;
		this.controls = new OrbitControls(camera, dom);
		this.controls.enableDamping = true;
		this.controls.dampingFactor = 0.08;
		this.controls.minDistance = 4.5;
		this.controls.maxDistance = 60;
		this.controls.maxPolarAngle = Math.PI * 0.495;
		this.controls.target.copy(TARGET);
		this.controls.zoomSpeed = 0.9;
		this.controls.panSpeed = 0.8;
		this.controls.screenSpacePanning = true;
		this.controls.mouseButtons = { LEFT: THREE.MOUSE.ROTATE, MIDDLE: THREE.MOUSE.DOLLY, RIGHT: THREE.MOUSE.PAN };
		this.controls.addEventListener("start", () => (this.anim = null));

		this.spinning = false;
		this.spinSpeed = 0.32; // rad/s
		this.anim = null;
		this.setView("reset", false);
	}

	/** Moves the camera to a named view, eased over 0.9 s unless animate is false. */
	setView(name, animate = true) {
		const v = VIEWS[name] ?? VIEWS.reset;
		const dir = new THREE.Vector3(...v.dir).normalize().applyQuaternion(this.turntable.quaternion);
		const to = TARGET.clone().addScaledVector(dir, this.fitDistance(v));
		if (!animate) {
			this.camera.position.copy(to);
			this.controls.target.copy(TARGET);
			this.controls.update();
			return;
		}
		this.anim = {
			t: 0,
			fromPos: this.camera.position.clone(),
			toPos: to,
			fromTarget: this.controls.target.clone(),
			toTarget: TARGET.clone(),
		};
	}

	/** Preset distance, pushed back when the viewport is too narrow to show the whole car. */
	fitDistance(v) {
		const vHalf = THREE.MathUtils.degToRad(this.camera.fov / 2);
		const hHalf = Math.atan(Math.tan(vHalf) * this.camera.aspect);
		const radius = v.fit ?? 10.2;
		return Math.max(v.dist, radius / Math.tan(Math.min(vHalf, hHalf)));
	}

	setSpinning(on) {
		this.spinning = on;
	}

	update(dt) {
		if (this.spinning) this.turntable.rotation.y += this.spinSpeed * dt;
		if (this.anim) {
			const a = this.anim;
			a.t = Math.min(1, a.t + dt / 0.9);
			const k = a.t < 0.5 ? 4 * a.t ** 3 : 1 - (-2 * a.t + 2) ** 3 / 2;
			// Swing around the target rather than cutting through the car.
			const from = a.fromPos.clone().sub(a.fromTarget);
			const to = a.toPos.clone().sub(a.toTarget);
			const len = THREE.MathUtils.lerp(from.length(), to.length(), k);
			const dir = from.normalize().lerp(to.normalize(), k);
			if (dir.lengthSq() < 1e-6) dir.set(0, 1, 0);
			dir.normalize();
			const target = a.fromTarget.clone().lerp(a.toTarget, k);
			this.camera.position.copy(target).addScaledVector(dir, len);
			this.controls.target.copy(target);
			if (a.t >= 1) this.anim = null;
		}
		this.controls.update();
	}
}
