import * as THREE from "three";
import { DIM, PROFILE as P, SPLITS as S } from "../VehicleConfig.js";
import { box, extrudeAcrossX, mirrorX, samples, surfacePatch, tube } from "../geometry/SurfaceBuilder.js";
import { bodyCap } from "./Body.js";
import { seamZ, zSamples } from "./common.js";
import { badge } from "./FrontEnd.js";

const TAIL = DIM.tailZ;

/** Rear bumper slot: rear fascia, light panel, plate frame, diffuser and tow hook. */
export function buildRearBumper(ctx, parts) {
	const { body, q, state } = ctx;
	const d = q.density;
	const fn = body.point;
	parts.push(
		"RearFascia",
		"Paint",
		surfacePatch(fn, { s0: P.wellTopEnd, s1: P.hoodEdge, ns: samples(22, d, 8), zList: zSamples(S.bumperRear, TAIL, d, 0.2), mirror: true }),
	);
	parts.push("RearFascia", "Paint", bodyCap(body, TAIL, new THREE.Vector3(0, 0, 1)));
	parts.push("ShutLines", "Trim", seamZ(fn, S.bumperRear, P.wellTopEnd + 0.02, P.hoodEdge - 0.004, samples(16, d, 6)));

	// Lower valance: the tail's own outline below the bumper line, in carbon, so the exhausts and
	// diffuser sit in a dark band the way they do on a race-prepared car.
	parts.push("Valance", "Carbon", valance(body, 1.5));

	// Carbon panel that carries the taillights, with the badge in the middle.
	parts.push("LightPanel", "Carbon", box(-2.05, 2.56, TAIL - 0.01, 2.05, 3.12, TAIL + 0.04));
	parts.push("Badge", "Chrome", badge(0.15, TAIL + 0.04, 2.84, 1));

	// Plate frame.
	const outer = roundedRect(1.05, 0.34, 0.12);
	const shape = new THREE.Shape(outer);
	shape.holes.push(new THREE.Path(roundedRect(0.98, 0.27, 0.08)));
	const frame = new THREE.ExtrudeGeometry(shape, { depth: 0.04, bevelEnabled: false, curveSegments: 4 });
	frame.translate(0, 1.88, TAIL);
	parts.push("PlateFrame", "Trim", frame);

	const wide = state.rearBumper !== "street";
	const halfW = wide ? 2.25 : 1.8;
	const rampTop = wide ? 1.02 : 0.96;
	const ramp = [[6.2, 0.6], [6.9, 0.6], [TAIL + 0.2, rampTop], [TAIL + 0.2, rampTop + 0.06], [6.9, 0.66], [6.2, 0.66]];
	parts.push("Diffuser", "Carbon", extrudeAcrossX(ramp, -halfW, halfW));
	const strakes = wide ? [-1.65, -0.85, 0, 0.85, 1.65] : [-1.1, 0, 1.1];
	for (const x of strakes) {
		const fin = extrudeAcrossX([[6.9, 0.6], [TAIL + 0.2, rampTop], [TAIL + 0.2, 0.7], [7.5, 0.56]], x - 0.025, x + 0.025);
		parts.push("Diffuser", "Carbon", fin);
	}
	parts.push("RearFog", "Taillight", box(-0.24, rampTop - 0.16, TAIL + 0.12, 0.24, rampTop - 0.06, TAIL + 0.18));
	if (wide) {
		const hook = new THREE.TorusGeometry(0.11, 0.03, 6, 14);
		hook.translate(0.62, 1.16, TAIL + 0.1);
		parts.push("TowHook", "Brake", hook);
	}
}

/** The body outline at the tail, clipped to y <= yCut, as a thin plate on the tail face. */
function valance(body, yCut) {
	const pts = body.outline(TAIL, 64);
	const clipped = [];
	for (let i = 0; i < pts.length; i++) {
		const a = pts[i];
		const b = pts[(i + 1) % pts.length];
		const aIn = a[1] <= yCut;
		const bIn = b[1] <= yCut;
		if (aIn) clipped.push(a);
		if (aIn !== bIn) {
			const t = (yCut - a[1]) / (b[1] - a[1]);
			clipped.push([a[0] + t * (b[0] - a[0]), yCut]);
		}
	}
	const shape = new THREE.Shape(clipped.map(([x, y]) => new THREE.Vector2(x * 0.992, y)));
	const geo = new THREE.ExtrudeGeometry(shape, { depth: 0.05, bevelEnabled: false, curveSegments: 1 });
	geo.translate(0, 0, TAIL + 0.004);
	return geo;
}

function roundedRect(hw, hh, r) {
	const pts = [];
	const corners = [[hw - r, hh - r, 0], [-hw + r, hh - r, Math.PI / 2], [-hw + r, -hh + r, Math.PI], [hw - r, -hh + r, 1.5 * Math.PI]];
	for (const [cx, cy, a0] of corners) {
		for (let i = 0; i <= 3; i++) {
			const a = a0 + (i / 3) * (Math.PI / 2);
			pts.push(new THREE.Vector2(cx + r * Math.cos(a), cy + r * Math.sin(a)));
		}
	}
	return pts;
}

/** Exhaust slot: burnt-titanium tips plus the pipes that feed them under the car. */
export function buildExhaust(ctx, parts) {
	const { q, state } = ctx;
	const layout = {
		quad: { y: 1.24, r: 0.15, xs: [1.22, 1.6] },
		dual: { y: 1.24, r: 0.23, xs: [1.45] },
		center: { y: 1.2, r: 0.19, xs: [0.26] },
	}[state.exhaust] ?? { y: 1.24, r: 0.15, xs: [1.22, 1.6] };
	const seg = samples(20, q.density, 10);
	for (const x of layout.xs) {
		for (const sgn of [1, -1]) {
			const tip = exhaustTip(layout.r, 0.55, seg);
			tip.translate(sgn * x, layout.y, TAIL - 0.35);
			parts.push("ExhaustTips", "Bronze", tip);
			const back = new THREE.CircleGeometry(layout.r * 0.8, seg);
			back.translate(sgn * x, layout.y, TAIL + 0.02);
			parts.push("ExhaustTips", "Trim", back);
		}
	}
	// One pipe per side runs forward under the car.
	const xPipe = layout.xs[0];
	const pipe = tube([[xPipe, layout.y, TAIL - 0.3], [xPipe * 0.9, 0.95, 7.2], [1.0, 0.72, 5.5], [0.6, 0.7, 0.5], [0.4, 0.72, -3.5]], 0.11, samples(24, q.density, 8), 8);
	parts.push("ExhaustPipes", "AlloyDark", pipe);
	parts.push("ExhaustPipes", "AlloyDark", mirrorX(pipe));
}

/** Lathe profile of a tip: outer shell, rolled lip, inner wall. Built along +Z. */
function exhaustTip(r, length, seg) {
	const pts = [
		[r * 0.92, 0],
		[r, 0.05],
		[r, length - 0.03],
		[r * 0.97, length],
		[r * 0.86, length + 0.005],
		[r * 0.84, length - 0.25],
	].map(([a, b]) => new THREE.Vector2(a, b));
	const geo = new THREE.LatheGeometry(pts, seg);
	geo.rotateX(Math.PI / 2);
	return geo;
}
