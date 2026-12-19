import * as THREE from "three";
import { DIM, PROFILE as P, SPLITS as S } from "../VehicleConfig.js";
import { box, extrudeAlongZ, extrudeUp, mirrorX, rod, samples, surfacePatch, tube } from "../geometry/SurfaceBuilder.js";
import { bodyCap } from "./Body.js";
import { seamZ, zSamples } from "./common.js";

/** Front bumper slot: fascia, openings, intercooler, splitter, canards and tow hooks. */
export function buildFrontBumper(ctx, parts) {
	const { body, q, state } = ctx;
	const d = q.density;
	const z0 = DIM.noseZ;
	const fn = body.point;

	parts.push(
		"Fascia",
		"Paint",
		surfacePatch(fn, { s0: P.wellTopEnd, s1: 1, ns: samples(30, d, 10), zList: zSamples(z0, S.bumperFront, d, 0.18), mirror: true }),
	);
	parts.push("Fascia", "Paint", bodyCap(body, z0, new THREE.Vector3(0, 0, -1)));
	parts.push("ShutLines", "Trim", seamZ(fn, S.bumperFront, P.wellTopEnd + 0.02, 1, samples(24, d, 8)));

	// Upper grille with the badge.
	const upper = [[-1.2, 1.94], [1.2, 1.94], [1.32, 2.28], [-1.32, 2.28]];
	parts.push("UpperGrille", "Trim", extrudeAlongZ(upper, z0 - 0.04, z0 + 0.02, 0.012));
	parts.push("Badge", "Chrome", badge(0.17, z0 - 0.06, 2.11));

	if (state.frontBumper === "street") buildStreet(ctx, parts, z0);
	else buildTrack(ctx, parts, z0);
}

/** Original Arcfire mark: an arrowhead split by a flame notch. */
export function badge(size, z, y, facing = -1) {
	const s = size;
	const pts = [[0, -s], [s * 1.1, s * 0.55], [s * 0.45, s * 0.45], [0, s * 0.05], [-s * 0.45, s * 0.45], [-s * 1.1, s * 0.55]];
	const geo = extrudeAlongZ(pts, 0, 0.03, 0.008);
	geo.translate(0, y, facing < 0 ? z - 0.03 : z);
	return geo;
}

function buildTrack(ctx, parts, z0) {
	const { body, q } = ctx;
	// Lower opening: a hexagonal frame standing proud of the fascia.
	const opening = [[-1.72, 0.98], [1.72, 0.98], [2.18, 1.3], [2.02, 1.82], [-2.02, 1.82], [-2.18, 1.3]];
	parts.push("LowerOpening", "Trim", extrudeAlongZ(opening, z0 - 0.08, z0 + 0.02, 0.015));

	// Exposed intercooler: dark core, alloy fins and end tanks.
	parts.push("Intercooler", "Trim", box(-1.55, 1.08, z0 - 0.24, 1.55, 1.7, z0 - 0.08));
	const fins = samples(12, q.density, 6);
	for (let i = 0; i < fins; i++) {
		const y = 1.11 + (i * 0.56) / (fins - 1);
		parts.push("Intercooler", "Alloy", box(-1.5, y - 0.012, z0 - 0.255, 1.5, y + 0.012, z0 - 0.235));
	}
	for (const sgn of [-1, 1]) {
		parts.push("Intercooler", "Alloy", box(sgn * 1.55, 1.04, z0 - 0.26, sgn * 1.74, 1.74, z0 - 0.07));
	}
	const pipe = tube([[1.66, 1.62, z0 - 0.12], [1.95, 1.7, z0 + 0.15], [2.1, 1.78, z0 + 0.7], [2.05, 1.85, z0 + 1.2]], 0.075, samples(16, q.density, 6), 8);
	parts.push("ChargePipes", "AlloyDark", pipe);
	parts.push("ChargePipes", "AlloyDark", mirrorX(pipe));

	// Air dam behind the splitter, then the carbon splitter with its end fences and stays.
	parts.push("AirDam", "Trim", box(-2.45, 0.47, z0 + 0.0, 2.45, 1.0, z0 + 1.25));
	const plan = [[-2.55, z0 - 0.62], [2.55, z0 - 0.62], [3.05, z0 - 0.22], [3.05, z0 + 1.35], [-3.05, z0 + 1.35], [-3.05, z0 - 0.22]];
	parts.push("Splitter", "Carbon", extrudeUp(plan, 0.41, 0.48, 0.012));
	for (const sgn of [-1, 1]) {
		parts.push("Splitter", "Carbon", box(sgn * 3.0, 0.47, z0 - 0.15, sgn * 3.07, 0.78, z0 + 1.1));
		parts.push("SplitterRods", "Alloy", rod([sgn * 1.95, 0.48, z0 - 0.45], [sgn * 1.85, 1.02, z0 - 0.05], 0.03, 6));
	}

	// Canards: two carbon blades on each bumper corner.
	for (const [y, len] of [[1.18, 0.52], [1.58, 0.42]]) {
		const zc = z0 + 0.35;
		const x = body.sideX(y, zc) - 0.04;
		const blade = extrudeUp([[0, 0], [len, 0.22], [len * 0.85, 0.34], [0, 0.78]], 0, 0.035);
		blade.rotateZ(0.12);
		blade.translate(x, y, zc);
		parts.push("Canards", "Carbon", blade);
		parts.push("Canards", "Carbon", mirrorX(blade));
	}

	// Tow hooks in the accent colour.
	for (const sgn of [-1, 1]) {
		const hook = new THREE.TorusGeometry(0.12, 0.032, 6, 14);
		hook.translate(sgn * 1.88, 1.22, z0 - 0.15);
		parts.push("TowHooks", "Brake", hook);
	}
}

function buildStreet(ctx, parts, z0) {
	const opening = [[-1.55, 1.04], [1.55, 1.04], [1.78, 1.3], [1.62, 1.6], [-1.62, 1.6], [-1.78, 1.3]];
	parts.push("LowerOpening", "Trim", extrudeAlongZ(opening, z0 - 0.06, z0 + 0.02, 0.012));
	for (const y of [1.18, 1.32, 1.46]) parts.push("LowerOpening", "AlloyDark", box(-1.5, y - 0.02, z0 - 0.09, 1.5, y + 0.02, z0 - 0.05));
	parts.push("AirDam", "Trim", box(-2.4, 0.76, z0 + 0.0, 2.4, 1.0, z0 + 0.7));
	const lip = [[-2.45, z0 - 0.22], [2.45, z0 - 0.22], [2.85, z0 + 0.65], [-2.85, z0 + 0.65]];
	parts.push("LipSpoiler", "Carbon", extrudeUp(lip, 0.72, 0.77, 0.01));
	for (const sgn of [-1, 1]) {
		parts.push("FogLights", "Headlight", box(sgn * 1.72, 1.24, z0 - 0.07, sgn * 2.02, 1.34, z0 - 0.02));
	}
}
