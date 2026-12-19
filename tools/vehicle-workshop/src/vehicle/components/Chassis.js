import { DIM } from "../VehicleConfig.js";
import { box, mirrorX, rod, samples, tube } from "../geometry/SurfaceBuilder.js";

/**
 * Chassis: the mechanical parts you glimpse through the wheels and under the car. Coilovers,
 * control arms, a radiator behind the front opening and the rear subframe.
 */
export function buildChassis(ctx, parts) {
	const { q, trackX } = ctx;
	for (const za of [DIM.frontAxleZ, DIM.rearAxleZ]) {
		const xIn = trackX - 0.78;
		const bottom = [xIn, 0.95, za + 0.05];
		const top = [xIn - 0.32, 2.45, za - 0.05];
		const damper = rod(bottom, top, 0.07, 10);
		parts.push("Coilovers", "AlloyDark", damper);
		parts.push("Coilovers", "AlloyDark", mirrorX(damper));
		// Spring: a helix around the damper, in the accent colour.
		const turns = 6;
		const n = samples(turns * 10, q.density, turns * 3);
		const pts = [];
		for (let i = 0; i <= n; i++) {
			const t = i / n;
			const a = t * turns * Math.PI * 2;
			const cx = bottom[0] + (top[0] - bottom[0]) * (0.15 + 0.65 * t);
			const cy = bottom[1] + (top[1] - bottom[1]) * (0.15 + 0.65 * t);
			const cz = bottom[2] + (top[2] - bottom[2]) * (0.15 + 0.65 * t);
			pts.push([cx + 0.17 * Math.cos(a), cy, cz + 0.17 * Math.sin(a)]);
		}
		const spring = tube(pts, 0.03, n, q.rivets ? 5 : 3);
		parts.push("Springs", "Brake", spring);
		parts.push("Springs", "Brake", mirrorX(spring));
		// Lower A-arm.
		for (const dz of [-0.65, 0.65]) {
			const arm = rod([trackX - 0.3, 0.78, za], [trackX - 1.75, 0.82, za + dz], 0.05, 6);
			parts.push("ControlArms", "AlloyDark", arm);
			parts.push("ControlArms", "AlloyDark", mirrorX(arm));
		}
		const knuckle = box(trackX - 0.42, 0.75, za - 0.12, trackX - 0.24, 1.75, za + 0.12);
		parts.push("ControlArms", "AlloyDark", knuckle);
		parts.push("ControlArms", "AlloyDark", mirrorX(knuckle));
		// Crossmember tying both sides together.
		parts.push("Subframe", "AlloyDark", box(-(trackX - 1.7), 0.7, za - 0.35, trackX - 1.7, 0.9, za + 0.35));
	}
	// Radiator behind the intercooler.
	parts.push("Radiator", "AlloyDark", box(-1.7, 1.05, DIM.noseZ + 0.35, 1.7, 2.0, DIM.noseZ + 0.5));
}
