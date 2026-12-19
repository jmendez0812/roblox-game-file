import { DIM, PROFILE as P } from "../VehicleConfig.js";
import { box, extrudeAcrossX, extrudeAlongZ, mirrorX, shellStrip } from "../geometry/SurfaceBuilder.js";

/** Side skirts slot: carbon blades between the wheels, with winglets and marker lights. */
export function buildSideSkirts(ctx, parts) {
	const { state } = ctx;
	if (state.sideSkirts === "none") return;
	const outer = state.fenders === "stock" ? 3.2 : 3.46;
	const z0 = DIM.frontAxleZ + DIM.archRadius + 0.08;
	const z1 = DIM.rearAxleZ - DIM.archRadius - 0.08;
	let blade;
	if (state.sideSkirts === "slim") {
		blade = extrudeAlongZ([[2.6, 0.6], [outer - 0.22, 0.52], [outer - 0.19, 0.57], [2.6, 0.72]], z0, z1, 0.01);
	} else {
		blade = extrudeAlongZ(
			[[2.6, 0.6], [outer, 0.46], [outer + 0.05, 0.5], [outer, 0.6], [outer - 0.26, 0.68], [2.6, 0.8]],
			z0,
			z1,
			0.012,
		);
		for (const [a, b] of [[z0, z0 + 0.45], [z1 - 0.45, z1]]) {
			const front = a === z0;
			const fin = extrudeAcrossX(
				front
					? [[a, 0.5], [b, 0.5], [a + 0.12, 1.05], [a, 1.05]]
					: [[a, 0.5], [b, 0.5], [b, 1.05], [b - 0.12, 1.05]],
				outer - 0.16,
				outer - 0.1,
			);
			parts.push("SkirtWinglets", "Carbon", fin);
			parts.push("SkirtWinglets", "Carbon", mirrorX(fin));
		}
		const marker = box(outer - 0.02, 0.6, z1 - 1.05, outer + 0.02, 0.66, z1 - 0.65);
		parts.push("SkirtMarkers", "Indicator", marker);
		parts.push("SkirtMarkers", "Indicator", mirrorX(marker));
	}
	parts.push("SideSkirts", "Carbon", blade);
	parts.push("SideSkirts", "Carbon", mirrorX(blade));
}

/** Downforce airfoil in the (z, y) plane: flat top, curved underside, leading edge at the origin. */
function airfoil(chord, thickness, incidence, n = 14) {
	const pts = [];
	const half = (x) =>
		5 * thickness * (0.2969 * Math.sqrt(x) - 0.126 * x - 0.3516 * x * x + 0.2843 * x ** 3 - 0.1036 * x ** 4);
	const camber = (x) => -0.05 * 4 * x * (1 - x);
	const xs = [];
	for (let i = 0; i <= n; i++) xs.push((1 - Math.cos((Math.PI * i) / n)) / 2);
	for (let i = n; i >= 0; i--) pts.push([xs[i], camber(xs[i]) + half(xs[i])]);
	for (let i = 1; i < n; i++) pts.push([xs[i], camber(xs[i]) - half(xs[i])]);
	const c = Math.cos(incidence);
	const s = Math.sin(incidence);
	return pts.map(([x, y]) => [x * chord * c - y * chord * s, x * chord * s + y * chord * c]);
}

/** Spoiler slot: GT wing, ducktail, or nothing. */
export function buildSpoiler(ctx, parts) {
	const { body, state } = ctx;
	if (state.spoiler === "none") return;
	if (state.spoiler === "ducktail") {
		const za = 7.3;
		const zb = DIM.tailZ - 0.03;
		const lip = shellStrip(body.point, {
			s0: P.hoodEdge + 0.01,
			s1: 1,
			z0: za,
			z1: zb,
			ns: 8,
			nz: 6,
			thickness: (s, z) => 0.005 + 0.26 * ((z - za) / (zb - za)) ** 1.6,
			mirror: true,
		});
		parts.push("Ducktail", "Carbon", lip.top);
		parts.push("Ducktail", "Carbon", lip.walls);
		return;
	}

	const span = 3.08;
	const le = [6.95, 4.74];
	const inc = 0.2;
	const foil = airfoil(1.45, 0.12, inc).map(([z, y]) => [z + le[0], y + le[1]]);
	parts.push("Wing", "Carbon", extrudeAcrossX(foil, -span, span));
	// Gurney flap on the trailing edge.
	const te = [le[0] + 1.45 * Math.cos(inc), le[1] + 1.45 * Math.sin(inc)];
	parts.push("Wing", "Carbon", box(-span, te[1] - 0.01, te[0] - 0.035, span, te[1] + 0.09, te[0]));
	// End plates.
	const plate = extrudeAcrossX([[6.75, 4.42], [8.62, 4.62], [8.68, 5.32], [6.95, 5.02]], span, span + 0.06);
	parts.push("WingEndPlates", "Carbon", plate);
	parts.push("WingEndPlates", "Carbon", mirrorX(plate));
	// Uprights rising from the deck lid into the wing.
	const deckY = body.topY(1.3, 7.6);
	const upright = extrudeAcrossX(
		[[7.28, deckY - 0.04], [7.9, deckY - 0.04], [7.72, 4.86], [7.38, 4.86]],
		1.26,
		1.34,
	);
	parts.push("WingUprights", "AlloyDark", upright);
	parts.push("WingUprights", "AlloyDark", mirrorX(upright));
	const pad = box(1.18, deckY - 0.05, 7.22, 1.42, deckY + 0.04, 7.96);
	parts.push("WingUprights", "Trim", pad);
	parts.push("WingUprights", "Trim", mirrorX(pad));
}
