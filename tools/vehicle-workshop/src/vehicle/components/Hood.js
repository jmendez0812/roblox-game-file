import * as THREE from "three";
import { PROFILE as P, SPLITS as S } from "../VehicleConfig.js";
import { mirrorX, samples, shellStrip, surfacePatch } from "../geometry/SurfaceBuilder.js";
import { placeOnSurface, seamS, smooth, zSamples } from "./common.js";

/** Hood slot: the hood skin plus its vents, scoop and pins. */
export function buildHood(ctx, parts) {
	const { body, q, state } = ctx;
	const d = q.density;
	const fn = body.point;

	parts.push(
		"Hood",
		"Paint",
		surfacePatch(fn, { s0: P.hoodEdge, s1: 1, ns: samples(14, d, 5), zList: zSamples(S.bumperFront, S.cowl, d, 0.22), mirror: true }),
	);
	parts.push("ShutLines", "Trim", seamS(fn, P.hoodEdge, S.bumperFront, S.cowl, samples(20, d, 6)));

	// Hood pins at the front corners.
	const pin = new THREE.CylinderGeometry(0.11, 0.11, 0.03, 12);
	placeOnSurface(pin, fn, body.topS(1.75, -6.15), -6.15, 0.012);
	parts.push("HoodPins", "Chrome", pin);
	parts.push("HoodPins", "Chrome", mirrorX(pin));

	if (state.hood === "vented") {
		vent(ctx, parts, 1.25, 2.15, -6.25, -5.35, 5, true);
		vent(ctx, parts, 0, 0.78, -5.0, -3.95, 5, true);
		vent(ctx, parts, 1.15, 1.85, -3.75, -3.1, 3, true);
	} else if (state.hood === "scoop") {
		scoop(ctx, parts);
	}
}

/**
 * A louvered vent on the hood between half-widths xa..xb (right side, mirrored) and za..zb:
 * a carbon pad, a dark recess and painted slats running across the car.
 */
function vent(ctx, parts, xa, xb, za, zb, slats, mirror) {
	const { body } = ctx;
	const fn = body.point;
	const zm = (za + zb) / 2;
	const s0 = body.topS(xb, zm);
	const s1 = Math.min(1, body.topS(xa, zm));
	const pad = shellStrip(fn, { s0: s0 - 0.008, s1: Math.min(1, s1 + 0.008), z0: za - 0.06, z1: zb + 0.06, ns: 5, nz: 5, thickness: 0.014, mirror });
	parts.push("HoodVents", "Carbon", pad.top);
	parts.push("HoodVents", "Carbon", pad.walls);
	const recess = shellStrip(fn, { s0, s1, z0: za, z1: zb, ns: 5, nz: 5, thickness: 0.02, mirror });
	parts.push("HoodVents", "Trim", recess.top);
	parts.push("HoodVents", "Trim", recess.walls);
	const pitch = (zb - za) / slats;
	for (let i = 0; i < slats; i++) {
		const z0 = za + pitch * (i + 0.2);
		const slat = shellStrip(fn, { s0, s1, z0, z1: z0 + pitch * 0.38, ns: 5, nz: 2, thickness: 0.055, mirror });
		parts.push("HoodVents", "Paint", slat.top);
		parts.push("HoodVents", "Paint", slat.walls);
	}
}

/** Ram-air scoop: rises from the hood toward a dark mouth at the front. */
function scoop(ctx, parts) {
	const { body } = ctx;
	const fn = body.point;
	const za = -5.7;
	const zb = -3.2;
	const s0 = body.topS(0.9, (za + zb) / 2);
	const thickness = (s, z) => {
		const t = (z - za) / (zb - za);
		const edge = smooth(Math.min(1, Math.max(0, (s - s0) / ((1 - s0) * 0.35))));
		return 0.32 * Math.pow(1 - t, 0.8) * edge + 0.002;
	};
	const sc = shellStrip(fn, { s0, s1: 1, z0: za, z1: zb, ns: 10, nz: 12, thickness, mirror: true });
	parts.push("HoodScoop", "Paint", sc.top);
	parts.push("HoodScoop", "Trim", sc.wallParts.zStart);
	parts.push("HoodScoop", "Paint", sc.wallParts.sStart);
}
