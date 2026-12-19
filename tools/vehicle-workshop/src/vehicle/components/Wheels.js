import * as THREE from "three";
import { DIM } from "../VehicleConfig.js";
import { PartSet } from "./common.js";

/**
 * Wheels slot. Each wheel is built once in a local frame (spin axis +Y, outer face toward +Y),
 * then placed at the four corners. Brakes are separate groups so a game can spin the wheel
 * without spinning the caliper.
 */

const R = DIM.tireRadius;
const RIM = DIM.rimRadius;
const HW = DIM.tireWidth / 2;

function tireProfile(grooves) {
	const pts = [
		[RIM + 0.01, -HW + 0.05],
		[R - 0.12, -HW - 0.02],
		[R - 0.04, -HW + 0.02],
		[R, -HW + 0.1],
	];
	if (grooves) {
		for (const g of [-0.27, 0, 0.27]) {
			pts.push([R, g - 0.045], [R - 0.045, g - 0.035], [R - 0.045, g + 0.035], [R, g + 0.045]);
		}
	}
	pts.push([R, HW - 0.1], [R - 0.04, HW - 0.02], [R - 0.12, HW + 0.02], [RIM + 0.01, HW - 0.05]);
	return pts.map(([r, y]) => new THREE.Vector2(r, y));
}

function rimProfile() {
	// Lathe normals point right of the direction of travel: run the lip inward, then the barrel
	// front to back, so the faces you see from outside point at the viewer.
	return [
		[RIM + 0.02, HW - 0.06],
		[RIM + 0.04, HW - 0.01],
		[0.9, HW + 0.005],
		[0.855, HW - 0.03],
		[0.84, HW - 0.12],
		[0.84, -HW + 0.1],
		[0.86, -HW + 0.03],
	].map(([r, y]) => new THREE.Vector2(r, y));
}

/** Polygon of one spoke from [radius, angle, width] stations, in the wheel face plane. */
function spokePoly(stations) {
	const left = [];
	const right = [];
	for (const [r, a, w] of stations) {
		const half = w / 2 / r;
		left.push(new THREE.Vector2(r * Math.cos(a + half), r * Math.sin(a + half)));
		right.push(new THREE.Vector2(r * Math.cos(a - half), r * Math.sin(a - half)));
	}
	return [...right, ...left.reverse()];
}

const DESIGNS = {
	strata: { count: 9, spokes: [[[0.27, 0, 0.17], [0.56, 0, 0.11], [0.87, 0, 0.17]]] },
	vortex: {
		count: 6,
		spokes: [
			[[0.28, 0.035, 0.08], [0.87, 0.13, 0.085]],
			[[0.28, -0.035, 0.08], [0.87, -0.13, 0.085]],
		],
	},
	monoblock: { count: 5, spokes: [[[0.27, 0, 0.25], [0.6, 0.03, 0.2], [0.87, 0.0, 0.38]]] },
};

/** Builds one wheel (tire + rim) as a group in the local frame. */
export function buildWheelTemplate(ctx) {
	const { q, state, materials } = ctx;
	const seg = q.wheelSegments;
	const parts = new PartSet("Wheels");
	parts.push("Tire", "Rubber", new THREE.LatheGeometry(tireProfile(q.tireRings > 0), seg));
	parts.push("RimBarrel", "Trim", new THREE.LatheGeometry(rimProfile(), seg));

	const design = DESIGNS[state.wheels] ?? DESIGNS.strata;
	const concave = 0.38;
	const depth = 0.1;
	for (let i = 0; i < design.count; i++) {
		const angle = (i / design.count) * Math.PI * 2;
		for (const stations of design.spokes) {
			const shape = new THREE.Shape(spokePoly(stations));
			const g = new THREE.ExtrudeGeometry(shape, {
				depth,
				bevelEnabled: true,
				bevelThickness: 0.015,
				bevelSize: 0.012,
				bevelSegments: 1,
				curveSegments: 2,
			});
			g.rotateX(-Math.PI / 2);
			g.applyMatrix4(new THREE.Matrix4().makeShear(0, 0, concave, 0, 0, 0));
			g.translate(0, 0.03, 0);
			g.rotateY(angle);
			parts.push("Rim", "AlloyDark", g);
		}
	}
	const hub = new THREE.CylinderGeometry(0.33, 0.33, 0.14, seg);
	hub.translate(0, 0.17, 0);
	parts.push("Rim", "AlloyDark", hub);
	const cap = new THREE.CylinderGeometry(0.12, 0.13, 0.05, 16);
	cap.translate(0, 0.265, 0);
	parts.push("CenterCap", "Chrome", cap);
	for (let i = 0; i < 5; i++) {
		const a = (i / 5) * Math.PI * 2 + 0.3;
		const lug = new THREE.CylinderGeometry(0.035, 0.04, 0.07, 6);
		lug.translate(0.215 * Math.cos(a), 0.27, 0.215 * Math.sin(a));
		parts.push("LugNuts", "Chrome", lug);
	}
	const ring = new THREE.RingGeometry(0.885, 0.925, seg);
	ring.rotateX(-Math.PI / 2);
	ring.translate(0, HW + 0.012, 0);
	parts.push("RimAccent", "Brake", ring);

	const group = new THREE.Group();
	parts.build(group, materials);
	return group;
}

/** Rotor, hat and caliper; the caliper starts pointing along local +X. */
export function buildBrakeTemplate(ctx) {
	const { q, materials } = ctx;
	const parts = new PartSet("Brakes");
	const rotor = new THREE.CylinderGeometry(0.74, 0.74, 0.08, q.wheelSegments);
	rotor.translate(0, -0.12, 0);
	parts.push("Rotor", "Alloy", rotor);
	const hat = new THREE.CylinderGeometry(0.34, 0.36, 0.2, 20);
	hat.translate(0, -0.03, 0);
	parts.push("Rotor", "AlloyDark", hat);

	const a = 0.52;
	const shape = new THREE.Shape();
	shape.absarc(0, 0, 0.8, -a, a, false);
	shape.absarc(0, 0, 0.5, a, -a, true);
	const caliper = new THREE.ExtrudeGeometry(shape, {
		depth: 0.3,
		bevelEnabled: true,
		bevelThickness: 0.03,
		bevelSize: 0.03,
		bevelSegments: 2,
		curveSegments: 8,
	});
	caliper.rotateX(-Math.PI / 2);
	caliper.translate(0, -0.29, 0);
	parts.push("Caliper", "Brake", caliper);

	const group = new THREE.Group();
	parts.build(group, materials);
	return group;
}

/** Positions the corner groups. Calipers sit up and toward the rear of each rotor. */
export function placeCorners(ctx, wheelTemplate, brakeTemplate) {
	const out = [];
	for (const [tag, z] of [["F", DIM.frontAxleZ], ["R", DIM.rearAxleZ]]) {
		for (const [side, sgn] of [["L", -1], ["R", 1]]) {
			const pos = new THREE.Vector3(sgn * ctx.trackX, R, z);
			const wheel = new THREE.Group();
			wheel.name = `Wheel_${tag}${side}`;
			wheel.position.copy(pos);
			wheel.rotation.z = -sgn * (Math.PI / 2);
			for (const m of wheelTemplate.children) wheel.add(m.clone());
			wheel.userData = { slot: "Wheels", corner: `${tag}${side}` };

			const brake = new THREE.Group();
			brake.name = `Brake_${tag}${side}`;
			brake.position.copy(pos);
			brake.rotation.x = sgn > 0 ? -2.094 : 1.047;
			const inner = new THREE.Group();
			inner.name = `Brake_${tag}${side}_Assembly`;
			inner.rotation.z = -sgn * (Math.PI / 2);
			for (const m of brakeTemplate.children) inner.add(m.clone());
			brake.add(inner);
			brake.userData = { slot: "Brakes", corner: `${tag}${side}` };
			out.push(wheel, brake);
		}
	}
	return out;
}
