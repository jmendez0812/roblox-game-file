import * as THREE from "three";
import { DIM } from "../VehicleConfig.js";
import { linspace, merge, surfacePatch } from "../geometry/SurfaceBuilder.js";

/**
 * Collects geometry per (part, material) and turns each pair into one named mesh.
 * Mesh names follow the game pipeline: "<Part>__<Material>", e.g. "Hood__Paint".
 */
export class PartSet {
	constructor(slot) {
		this.slot = slot;
		this.items = new Map();
	}

	push(part, material, geo) {
		if (!geo) return;
		const key = `${part}__${material}`;
		if (!this.items.has(key)) this.items.set(key, { part, material, geos: [] });
		this.items.get(key).geos.push(geo);
	}

	build(group, materials) {
		for (const { part, material, geos } of this.items.values()) {
			const geo = merge(geos);
			for (const g of geos) g.dispose();
			geo.computeBoundingSphere();
			const mesh = new THREE.Mesh(geo, materials[material]);
			mesh.name = `${part}__${material}`;
			mesh.castShadow = material !== "Glass";
			mesh.receiveShadow = true;
			mesh.userData = { slot: this.slot, part, material };
			group.add(mesh);
		}
		return group;
	}
}

/**
 * z samples along the body: coarse on straight runs, fine through the wheel arches, and always
 * landing exactly on the arch ends so the arch outline stays crisp.
 */
export function zSamples(z0, z1, density, coarse = 0.32, fine = 0.085) {
	const stops = [z0, z1];
	for (const za of [DIM.frontAxleZ, DIM.rearAxleZ]) {
		for (const z of [za - DIM.archRadius, za + DIM.archRadius]) if (z > z0 && z < z1) stops.push(z);
	}
	stops.sort((a, b) => a - b);
	const out = [];
	for (let i = 0; i < stops.length - 1; i++) {
		const a = stops[i];
		const b = stops[i + 1];
		const mid = (a + b) / 2;
		const inArch = [DIM.frontAxleZ, DIM.rearAxleZ].some((za) => Math.abs(mid - za) < DIM.archRadius);
		const step = (inArch ? fine : coarse) / density;
		const n = Math.max(2, Math.ceil((b - a) / step) + 1);
		const seg = linspace(a, b, n);
		if (i > 0) seg.shift();
		out.push(...seg);
	}
	return out;
}

/** A thin black strip on a surface along a constant z: panel gaps, shut lines, frames. */
export function seamZ(fn, z, s0, s1, ns, width = 0.028, lift = 0.006, mirror = true) {
	return surfacePatch(fn, { s0, s1, ns, z0: z - width / 2, z1: z + width / 2, nz: 2, offset: lift, mirror });
}

/** A thin strip along a constant s. The width is converted from world units to s. */
export function seamS(fn, s, z0, z1, nz, width = 0.028, lift = 0.006, mirror = true) {
	const zm = (z0 + z1) / 2;
	const a = fn(s - 0.002, zm);
	const b = fn(s + 0.002, zm);
	const rate = Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]) / 0.004;
	const ds = width / 2 / Math.max(rate, 1e-6);
	return surfacePatch(fn, { s0: s - ds, s1: s + ds, ns: 2, z0, z1, nz, offset: lift, mirror });
}

/** Unit normal of a parametric surface at (s, z), pointing the same way surfacePatch would. */
export function surfaceNormal(fn, s, z, side = 1) {
	const h = 1e-4;
	const p0 = new THREE.Vector3(...fn(s - h, z));
	const p1 = new THREE.Vector3(...fn(s + h, z));
	const q0 = new THREE.Vector3(...fn(s, z - h));
	const q1 = new THREE.Vector3(...fn(s, z + h));
	const ds = p1.sub(p0);
	const dz = q1.sub(q0);
	return new THREE.Vector3().crossVectors(ds, dz).multiplyScalar(side).normalize();
}

/** Stands a geometry built along +Y on a surface point, its +Y along the surface normal. */
export function placeOnSurface(geo, fn, s, z, lift = 0, side = 1) {
	const p = new THREE.Vector3(...fn(s, z));
	const n = surfaceNormal(fn, s, z, side);
	const q = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), n);
	geo.applyQuaternion(q);
	geo.translate(p.x + n.x * lift, p.y + n.y * lift, p.z + n.z * lift);
	return geo;
}

export const lerp = (a, b, t) => a + (b - a) * t;
export const smooth = (t) => t * t * (3 - 2 * t);
