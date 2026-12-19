import * as THREE from "three";
import { DIM } from "../VehicleConfig.js";
import { capFan, linspace, mirrorX, samples, shellStrip, surfacePatch } from "../geometry/SurfaceBuilder.js";
import { lerp, placeOnSurface, surfaceNormal } from "./common.js";

/**
 * Fenders slot: bolt-on widebody flares with exposed rivets, plus the fender vent behind each
 * front wheel and the intake ahead of each rear wheel. "stock" keeps the vents but drops the flares.
 */
export function buildFenders(ctx, parts) {
	const { state } = ctx;
	if (state.fenders !== "stock") {
		for (const zc of [DIM.frontAxleZ, DIM.rearAxleZ]) flare(ctx, parts, zc);
	}
	vents(ctx, parts);
}

/** Flare surface around one arch. Parameters: v across the band (0 body, 1 lip), phi around it. */
function flareSurface(body, zc) {
	const yc = DIM.tireRadius;
	const rl = DIM.archRadius + 0.03;
	const xo = DIM.flareOuter;
	const baseR = (phi) => DIM.archRadius + 0.52 - 0.24 * Math.max(0, Math.sin(phi));
	const band = (v, phi) => {
		const ry = Math.sin(phi);
		const rz = -Math.cos(phi);
		const rb = baseR(phi);
		const xb = body.sideX(yc + rb * ry, zc + rb * rz) - 0.012;
		const r = lerp(rb, rl, v);
		const x = xb + (xo - xb) * (1 - (1 - v) * (1 - v));
		return [x, yc + r * ry, zc + r * rz];
	};
	const lip = (v, phi) => {
		const ry = Math.sin(phi);
		const rz = -Math.cos(phi);
		return [xo - 0.36 * v, yc + rl * ry, zc + rl * rz];
	};
	return { band, lip, yc, rl, xo };
}

/** Picks the surface orientation whose normal points along `want` at the patch middle. */
function sideFor(fn, s, t, want) {
	return surfaceNormal(fn, s, t, 1).dot(want) >= 0 ? 1 : -1;
}

function flare(ctx, parts, zc) {
	const { body, q } = ctx;
	const f = flareSurface(body, zc);
	const p0 = 0;
	const p1 = Math.PI;
	const nPhi = samples(30, q.density, 12);
	const bandSide = sideFor(f.band, 0.5, Math.PI / 2, new THREE.Vector3(0.5, 1, 0));
	const band = surfacePatch(f.band, { s0: 0, s1: 1, ns: samples(7, q.density, 4), z0: p0, z1: p1, nz: nPhi, side: bandSide, mirror: true });
	parts.push("Flares", "Paint", band);
	const lipSide = sideFor(f.lip, 0.5, Math.PI / 2, new THREE.Vector3(0, -1, 0));
	parts.push("Flares", "Trim", surfacePatch(f.lip, { s0: 0, s1: 1, ns: 2, z0: p0, z1: p1, nz: nPhi, side: lipSide, mirror: true }));

	// Close the two ends of the flare against the body.
	for (const phi of [p0, p1]) {
		const outline = linspace(0, 1, 6).map((v) => new THREE.Vector3(...f.band(v, phi)));
		outline.push(new THREE.Vector3(...f.lip(1, phi)));
		const facing = new THREE.Vector3(0, -0.3, phi === p0 ? -1 : 1);
		const cap = capFan(outline, facing);
		parts.push("Flares", "Paint", cap);
		parts.push("Flares", "Paint", mirrorX(cap));
	}

	// Exposed rivets along the flare base.
	if (q.rivets) {
		const count = 11;
		for (let i = 0; i < count; i++) {
			const phi = 0.12 + ((Math.PI - 0.24) * i) / (count - 1);
			const rivet = new THREE.CylinderGeometry(0.05, 0.055, 0.035, 8);
			placeOnSurface(rivet, f.band, 0.28, phi, 0.01, bandSide);
			parts.push("Rivets", "Chrome", rivet);
			parts.push("Rivets", "Chrome", mirrorX(rivet));
		}
	}
}

function vents(ctx, parts) {
	const { body } = ctx;
	const fn = body.point;
	// Fender vent behind each front wheel: dark recess with three painted slats.
	{
		const za = -2.88;
		const zb = -2.4;
		const zm = (za + zb) / 2;
		const s0 = body.sideS(1.55, zm);
		const s1 = body.sideS(2.4, zm);
		const recess = shellStrip(fn, { s0, s1, z0: za, z1: zb, ns: 6, nz: 3, thickness: 0.016, mirror: true });
		parts.push("FenderVents", "Trim", recess.top);
		parts.push("FenderVents", "Trim", recess.walls);
		for (let i = 0; i < 3; i++) {
			const a = s0 + ((s1 - s0) * (i + 0.6)) / 3.4;
			const slat = shellStrip(fn, { s0: a, s1: a + (s1 - s0) * 0.08, z0: za, z1: zb, ns: 2, nz: 3, thickness: 0.06, mirror: true });
			parts.push("FenderVents", "Paint", slat.top);
			parts.push("FenderVents", "Paint", slat.walls);
		}
	}
	// Side intake ahead of each rear wheel, with carbon splitter blades.
	{
		const za = 2.3;
		const zb = 2.78;
		const zm = (za + zb) / 2;
		const s0 = body.sideS(1.0, zm);
		const s1 = body.sideS(1.95, zm);
		const recess = shellStrip(fn, { s0, s1, z0: za, z1: zb, ns: 6, nz: 3, thickness: 0.016, mirror: true });
		parts.push("SideIntakes", "Trim", recess.top);
		parts.push("SideIntakes", "Trim", recess.walls);
		for (const t of [0.33, 0.66]) {
			const z0 = lerp(za, zb, t) - 0.025;
			const blade = shellStrip(fn, { s0, s1, z0, z1: z0 + 0.05, ns: 4, nz: 2, thickness: 0.09, mirror: true });
			parts.push("SideIntakes", "Carbon", blade.top);
			parts.push("SideIntakes", "Carbon", blade.walls);
		}
	}
}
