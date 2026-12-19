import * as THREE from "three";
import { CABIN_KEYS, DIM, PROFILE as P, SPLITS as S } from "../VehicleConfig.js";
import { box, capFan, linspace, rod, samples, shellStrip, surfacePatch } from "../geometry/SurfaceBuilder.js";
import { placeOnSurface, seamS, seamZ, zSamples } from "./common.js";

/**
 * Body shell: fenders, doors, quarters, cowl, deck lid, underbody and wheel wells, plus the
 * greenhouse (windshield, roof, side and rear glass), mirrors and the interior seen through the glass.
 * The bumpers and hood are cut from the same surface in their own modules.
 */
export function buildBody(ctx, parts) {
	const { body, q } = ctx;
	const d = q.density;
	const fn = body.point;
	const sideNs = samples(20, d, 6);
	const topNs = samples(10, d, 4);
	const side = (z0, z1) => ({ s0: P.wellTopEnd, s1: P.hoodEdge, ns: sideNs, zList: zSamples(z0, z1, d), mirror: true });
	const top = (z0, z1) => ({ s0: P.hoodEdge, s1: 1, ns: topNs, zList: zSamples(z0, z1, d), mirror: true });

	parts.push("FrontFenders", "Paint", surfacePatch(fn, side(S.bumperFront, S.doorFront)));
	parts.push("Doors", "Paint", surfacePatch(fn, side(S.doorFront, S.doorRear)));
	parts.push("RearQuarters", "Paint", surfacePatch(fn, side(S.doorRear, S.bumperRear)));
	parts.push("Cowl", "Paint", surfacePatch(fn, top(S.cowl, S.doorFront)));
	parts.push("BeltDeck", "Paint", surfacePatch(fn, top(S.doorFront, S.deck)));
	parts.push("DeckLid", "Paint", surfacePatch(fn, top(S.deck, DIM.tailZ)));

	// Underbody: floor, wheel-well walls and well ceilings. Matte black, like a real undertray.
	const floorZ = zSamples(DIM.noseZ, DIM.tailZ, d, 0.8, 0.2);
	parts.push("Underbody", "Trim", surfacePatch(fn, { s0: 0, s1: P.floorEnd, ns: 3, zList: floorZ, mirror: true }));
	parts.push(
		"Underbody",
		"Trim",
		surfacePatch(fn, { s0: P.wellWallEnd, s1: P.wellTopEnd, ns: 3, zList: floorZ, mirror: true }),
	);
	for (const za of [DIM.frontAxleZ, DIM.rearAxleZ]) {
		const zl = zSamples(za - DIM.archRadius, za + DIM.archRadius, d);
		parts.push(
			"WheelWells",
			"Trim",
			surfacePatch(fn, { s0: P.floorEnd, s1: P.wellWallEnd, ns: 3, zList: zl, mirror: true }),
		);
	}

	// Shut lines.
	const shutNs = samples(16, d, 6);
	parts.push("ShutLines", "Trim", seamZ(fn, S.doorFront, P.wellTopEnd + 0.02, P.hoodEdge - 0.004, shutNs));
	parts.push("ShutLines", "Trim", seamZ(fn, S.doorRear, P.wellTopEnd + 0.02, P.hoodEdge - 0.004, shutNs));
	parts.push("ShutLines", "Trim", seamZ(fn, S.deck, P.hoodEdge, 1, samples(8, d, 3)));
	parts.push("ShutLines", "Trim", seamS(fn, P.hoodEdge, S.deck, DIM.tailZ - 0.05, samples(10, d, 3)));

	// Door handles: flush bars just under the belt line.
	const handleS = body.sideS(2.62, 1.2);
	const handle = shellStrip(fn, { s0: handleS - 0.012, s1: handleS + 0.012, z0: 0.75, z1: 1.35, ns: 3, nz: 4, thickness: 0.035, mirror: true });
	parts.push("DoorHandles", "Trim", handle.top);
	parts.push("DoorHandles", "Trim", handle.walls);

	buildCabin(ctx, parts);
	buildMirrors(ctx, parts);
	buildFuelCap(ctx, parts);
}

function buildCabin(ctx, parts) {
	const { cabin, q } = ctx;
	const d = q.density;
	const fn = cabin.point;
	const C = CABIN_KEYS;
	const sA = 0.4; // side glass top / roof rail
	const sB = 0.48; // A-pillar inner edge
	const sR = 0.53; // fastback glass outer edge
	const nz = (n) => samples(n, d, 3);
	const ns = (n) => samples(n, d, 3);
	const patch = (s0, s1, z0, z1, a, b) =>
		surfacePatch(fn, { s0, s1, ns: ns(a), z0, z1, nz: nz(b), mirror: true });

	parts.push("Windshield", "Glass", patch(sB, 1, C.zStart, C.zWindshieldTop, 10, 10));
	parts.push("APillars", "Paint", patch(sA, sB, C.zStart, C.zWindshieldTop, 3, 10));
	parts.push("Roof", "Paint", patch(sA, 1, C.zWindshieldTop, C.zRoofEnd, 12, 7));
	parts.push("SideGlass", "Glass", patch(0.05, sA, C.zStart, C.zRoofEnd, 7, 16));
	parts.push("QuarterGlass", "Glass", patch(0.05, sA, C.zRoofEnd, C.zQuarterEnd, 7, 5));
	parts.push("RearGlass", "Glass", patch(sR, 1, C.zRoofEnd, C.zEnd, 9, 14));
	parts.push("SailPanels", "Paint", patch(sA, sR, C.zRoofEnd, C.zEnd, 3, 14));
	parts.push("SailPanels", "Paint", patch(0, sA, C.zQuarterEnd, C.zEnd, 8, 10));
	parts.push("WindowTrim", "Trim", patch(0, 0.05, C.zStart, C.zQuarterEnd, 2, 18));

	// Window frames and the glass-to-roof seams.
	const seam = (geo) => parts.push("WindowTrim", "Trim", geo);
	seam(seamS(fn, sA, C.zStart + 0.1, C.zQuarterEnd, nz(18), 0.05));
	seam(seamS(fn, sR, C.zRoofEnd, C.zEnd, nz(12), 0.045));
	seam(seamZ(fn, C.zWindshieldTop, sA, 1, ns(10), 0.06));
	seam(seamZ(fn, C.zRoofEnd, sA, 1, ns(10), 0.05));
	seam(seamZ(fn, C.zRoofEnd, 0.05, sA, ns(6), 0.07));
	seam(seamZ(fn, C.zQuarterEnd, 0.0, sA, ns(6), 0.06));
	seam(seamZ(fn, C.zStart + 0.06, 0, 1, ns(14), 0.12, 0.012));

	// Louvers over the quarter windows.
	const louverCount = 5;
	for (let i = 0; i < louverCount; i++) {
		const z0 = C.zRoofEnd + 0.12 + i * ((C.zQuarterEnd - C.zRoofEnd - 0.2) / louverCount);
		const l = shellStrip(fn, { s0: 0.06, s1: sA - 0.02, z0, z1: z0 + 0.09, ns: 4, nz: 2, thickness: 0.05, mirror: true });
		parts.push("Louvers", "Trim", l.top);
		parts.push("Louvers", "Trim", l.walls);
	}

	// Wiper arms resting on the cowl.
	for (const x of [-1.25, 0.35]) {
		const y = ctx.body.topY(x, C.zStart + 0.25) + 0.06;
		parts.push("Wipers", "Trim", rod([x, y, C.zStart + 0.25], [x + 1.15, y + 0.22, C.zStart + 0.65], 0.025, 5));
	}

	buildInterior(ctx, parts);
}

function buildInterior(ctx, parts) {
	const { q } = ctx;
	// Tub: the dark floor and trim you see through the glass.
	parts.push("Interior", "Trim", box(-2.35, 2.2, -2.4, 2.35, 3.12, 5.6));
	// Dashboard with an instrument binnacle on the driver's side (left, -X).
	parts.push("Interior", "Trim", box(-2.3, 3.1, -2.35, 2.3, 3.55, -1.35));
	parts.push("Interior", "Trim", box(-1.6, 3.5, -1.75, -0.65, 3.72, -1.35));
	// Bucket seats with accent bolsters.
	for (const x of [-1.15, 1.15]) {
		parts.push("Seats", "Trim", box(x - 0.48, 3.1, -0.55, x + 0.48, 3.38, 0.55));
		const back = box(x - 0.5, 0, -0.12, x + 0.5, 1.35, 0.12);
		back.rotateX(-0.22);
		back.translate(0, 3.3, 0.75);
		parts.push("Seats", "Trim", back);
		for (const side of [-1, 1]) {
			const bolster = box(x + side * 0.5 - 0.07, 0, -0.16, x + side * 0.5 + 0.07, 1.2, 0.16);
			bolster.rotateX(-0.22);
			bolster.translate(0, 3.32, 0.74);
			parts.push("SeatAccents", "Brake", bolster);
		}
	}
	// Steering wheel on the left.
	const wheel = new THREE.TorusGeometry(0.36, 0.045, 6, samples(20, q.density, 10));
	wheel.rotateX(0.35);
	wheel.translate(-1.15, 3.78, -1.18);
	parts.push("SteeringWheel", "Trim", wheel);
	// Half cage behind the seats, visible through the fastback glass.
	const cage = [
		[[-2.05, 3.1, 1.5], [-1.85, 4.35, 1.25]],
		[[2.05, 3.1, 1.5], [1.85, 4.35, 1.25]],
		[[-1.85, 4.35, 1.25], [1.85, 4.35, 1.25]],
		[[-1.85, 4.35, 1.25], [1.6, 3.2, 3.6]],
		[[-1.95, 3.9, 1.35], [-1.7, 3.2, 3.6]],
		[[1.95, 3.9, 1.35], [1.7, 3.2, 3.6]],
	];
	for (const [a, b] of cage) parts.push("RollCage", "AlloyDark", rod(a, b, 0.055, 6));
}

function buildMirrors(ctx, parts) {
	const { cabin } = ctx;
	const z = CABIN_KEYS.zStart + 0.55;
	const base = cabin.point(0.1, z);
	const head = [base[0] + 0.62, base[1] + 0.22, z + 0.12];
	for (const sgn of [1, -1]) {
		const h = new THREE.SphereGeometry(1, 14, 10);
		h.scale(0.34, 0.2, 0.26);
		h.translate(sgn * head[0], head[1], head[2]);
		parts.push("Mirrors", "Paint", h);
		const face = new THREE.CircleGeometry(1, 14);
		face.scale(0.29, 0.16, 1);
		face.translate(sgn * head[0], head[1], head[2] + 0.235);
		parts.push("Mirrors", "Chrome", face);
		parts.push(
			"Mirrors",
			"Trim",
			rod([sgn * (base[0] - 0.05), base[1] + 0.05, z], [sgn * (head[0] - 0.18), head[1] - 0.04, head[2]], 0.045, 6),
		);
	}
}

function buildFuelCap(ctx, parts) {
	const geo = new THREE.CylinderGeometry(0.22, 0.22, 0.04, 16);
	placeOnSurface(geo, ctx.cabin.point, 0.22, 4.15, 0.01);
	parts.push("FuelCap", "Chrome", geo);
	const ring = new THREE.CylinderGeometry(0.26, 0.26, 0.025, 16);
	placeOnSurface(ring, ctx.cabin.point, 0.22, 4.15, 0.0);
	parts.push("FuelCap", "Trim", ring);
}

/** End caps used by the bumpers: the flat faces that close the nose and tail. */
export function bodyCap(body, z, facing) {
	const outline = body.outline(z, 48).map(([x, y]) => new THREE.Vector3(x, y, z));
	return capFan(outline, facing);
}

