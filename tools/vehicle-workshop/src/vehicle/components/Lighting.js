import * as THREE from "three";
import { DIM } from "../VehicleConfig.js";
import { box, extrudeAlongZ, mirrorX, shellStrip } from "../geometry/SurfaceBuilder.js";
import { placeOnSurface } from "./common.js";

const NOSE = DIM.noseZ;
const TAIL = DIM.tailZ;

/**
 * Lighting slot: wraparound LED headlights, blade taillights, indicators and underglow strips.
 * The design is original: angular "fang" headlights and twin horizontal tail blades joined by a
 * full-width bar, not any production car's signature.
 */
export function buildLighting(ctx, parts) {
	headlights(ctx, parts);
	taillights(ctx, parts);
	underglow(ctx, parts);
}

function onBody(ctx, parts, part, mat, s0, s1, z0, z1, thickness, ns = 5, nz = 6) {
	const g = shellStrip(ctx.body.point, { s0, s1, z0, z1, ns, nz, thickness, mirror: true });
	parts.push(part, mat, g.top);
	parts.push(part, mat, g.walls);
}

function headlights(ctx, parts) {
	const fn = ctx.body.point;
	// Dark housing that wraps the nose corner.
	onBody(ctx, parts, "HeadlightHousing", "Trim", 0.5, 0.735, NOSE + 0.02, NOSE + 0.78, 0.02, 7, 8);
	// LED eyebrow along the top edge and the fang dropping down the front edge.
	onBody(ctx, parts, "HeadlightLED", "Headlight", 0.675, 0.715, NOSE + 0.06, NOSE + 0.72, 0.04, 3, 8);
	onBody(ctx, parts, "HeadlightLED", "Headlight", 0.52, 0.69, NOSE + 0.05, NOSE + 0.13, 0.04, 6, 2);
	// Twin projectors.
	for (const z of [NOSE + 0.32, NOSE + 0.52]) {
		const rim = new THREE.CylinderGeometry(0.11, 0.12, 0.05, 14);
		placeOnSurface(rim, fn, 0.6, z, 0.02);
		parts.push("Projectors", "Chrome", rim);
		parts.push("Projectors", "Chrome", mirrorX(rim));
		const lens = new THREE.CylinderGeometry(0.075, 0.075, 0.03, 14);
		placeOnSurface(lens, fn, 0.6, z, 0.05);
		parts.push("Projectors", "Headlight", lens);
		parts.push("Projectors", "Headlight", mirrorX(lens));
	}
	// Daytime running light bar under each headlight, on the fascia.
	const drl = extrudeAlongZ([[1.42, 1.85], [2.2, 1.87], [2.26, 1.92], [1.46, 1.91]], NOSE - 0.06, NOSE + 0.01, 0);
	parts.push("DRL", "Headlight", drl);
	parts.push("DRL", "Headlight", mirrorX(drl));
	// Amber side markers on the bumper corners.
	onBody(ctx, parts, "SideMarkers", "Indicator", 0.3, 0.34, NOSE + 0.85, NOSE + 1.25, 0.03, 2, 3);
}

function taillights(ctx, parts) {
	// Wraparound housings on the tail corners with two LED blades each.
	onBody(ctx, parts, "TaillightHousing", "Trim", 0.5, 0.69, TAIL - 0.72, TAIL - 0.02, 0.02, 6, 7);
	onBody(ctx, parts, "TaillightLED", "Taillight", 0.535, 0.575, TAIL - 0.66, TAIL - 0.06, 0.04, 3, 6);
	onBody(ctx, parts, "TaillightLED", "Taillight", 0.615, 0.655, TAIL - 0.66, TAIL - 0.06, 0.04, 3, 6);
	// On the light panel: twin outward-pointing blades and a full-width bar.
	const z0 = TAIL + 0.04;
	const z1 = TAIL + 0.08;
	for (const [y0, y1] of [[2.64, 2.74], [2.86, 2.96]]) {
		const blade = extrudeAlongZ([[1.3, y0], [2.0, y0], [2.08, (y0 + y1) / 2], [2.0, y1], [1.38, y1]], z0, z1);
		parts.push("TaillightLED", "Taillight", blade);
		parts.push("TaillightLED", "Taillight", mirrorX(blade));
	}
	parts.push("LightBar", "Taillight", box(-1.2, 3.0, z0, 1.2, 3.035, z1));
	// Amber indicators low on the bumper corners.
	const ind = box(2.18, 1.14, TAIL - 0.02, 2.3, 1.52, TAIL + 0.04);
	parts.push("RearIndicators", "Indicator", ind);
	parts.push("RearIndicators", "Indicator", mirrorX(ind));
}

function underglow(ctx, parts) {
	// The strips always export, so the game can light them; the viewer shows them only when on.
	const strips = [
		box(2.3, 0.5, -3.0, 2.42, 0.56, 3.0),
		box(-1.8, 0.62, NOSE + 1.2, 1.8, 0.68, NOSE + 1.32),
		box(-1.6, 0.6, TAIL - 1.6, 1.6, 0.66, TAIL - 1.48),
	];
	parts.push("Underglow", "Underglow", strips[0]);
	parts.push("Underglow", "Underglow", mirrorX(strips[0]));
	parts.push("Underglow", "Underglow", strips[1]);
	parts.push("Underglow", "Underglow", strips[2]);
}

/** Viewer-only glow on the ground and soft lights under the car. Never exported. */
export function createUnderglowFX() {
	const group = new THREE.Group();
	group.name = "UnderglowFX";
	group.userData.noExport = true;
	const tex = glowTexture();
	const mat = new THREE.MeshBasicMaterial({ map: tex, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, color: "#3fe6ff" });
	const plane = new THREE.Mesh(new THREE.PlaneGeometry(10, 19), mat);
	plane.rotation.x = -Math.PI / 2;
	plane.position.y = 0.03;
	plane.renderOrder = 2;
	group.add(plane);
	for (const z of [-4, 0, 4]) {
		const l = new THREE.PointLight("#3fe6ff", 6, 6, 2);
		l.position.set(0, 0.35, z);
		group.add(l);
	}
	group.userData.setColor = (c) => {
		mat.color.set(c);
		for (const ch of group.children) if (ch.isLight) ch.color.set(c);
	};
	return group;
}

function glowTexture() {
	if (typeof document === "undefined") return null;
	const c = document.createElement("canvas");
	c.width = 64;
	c.height = 128;
	const g = c.getContext("2d");
	const grad = g.createRadialGradient(32, 64, 4, 32, 64, 60);
	grad.addColorStop(0, "rgba(255,255,255,0.9)");
	grad.addColorStop(0.5, "rgba(255,255,255,0.35)");
	grad.addColorStop(1, "rgba(255,255,255,0)");
	g.fillStyle = grad;
	g.scale(1, 1);
	g.fillRect(0, 0, 64, 128);
	const t = new THREE.CanvasTexture(c);
	t.colorSpace = THREE.SRGBColorSpace;
	return t;
}
