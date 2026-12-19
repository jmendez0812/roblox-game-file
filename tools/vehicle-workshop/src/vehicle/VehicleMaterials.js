import * as THREE from "three";
import { PAINT_FINISHES } from "./VehicleConfig.js";

/**
 * One shared material per surface type. Names match the game's material list in art/kit.py
 * (Paint, Glass, Trim, Carbon, Chrome, Alloy, AlloyDark, Bronze, Rubber, Brake, Headlight,
 * Taillight, Indicator), so an exported mesh named "Hood__Paint" maps straight onto the pipeline.
 * "Underglow" is the one extra: the game has no material for it yet.
 */

const hasDOM = typeof document !== "undefined";

/** Twill carbon weave drawn on a canvas; exported with the model as a PNG. */
function carbonTexture() {
	if (!hasDOM) return null;
	const size = 256;
	const c = document.createElement("canvas");
	c.width = c.height = size;
	const g = c.getContext("2d");
	g.fillStyle = "#121316";
	g.fillRect(0, 0, size, size);
	const cell = 16;
	for (let y = 0; y < size; y += cell) {
		for (let x = 0; x < size; x += cell) {
			// 2x2 twill: tows alternate direction and step one cell per row.
			const horizontal = (Math.floor(x / cell) + Math.floor(y / cell)) % 4 < 2;
			const grad = horizontal
				? g.createLinearGradient(x, y, x, y + cell)
				: g.createLinearGradient(x, y, x + cell, y);
			grad.addColorStop(0, "#17191d");
			grad.addColorStop(0.45, "#3a3e46");
			grad.addColorStop(0.55, "#2c3037");
			grad.addColorStop(1, "#141518");
			g.fillStyle = grad;
			g.fillRect(x + 0.5, y + 0.5, cell - 1, cell - 1);
		}
	}
	const tex = new THREE.CanvasTexture(c);
	tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
	tex.colorSpace = THREE.SRGBColorSpace;
	tex.anisotropy = 8;
	tex.repeat.set(3, 3);
	tex.name = "CarbonWeave";
	return tex;
}

export function createMaterials() {
	const m = {};
	m.Paint = new THREE.MeshPhysicalMaterial({
		name: "Paint",
		color: "#a3a9b0",
		metalness: 0.72,
		roughness: 0.3,
		clearcoat: 1,
		clearcoatRoughness: 0.04,
		envMapIntensity: 1.15,
	});
	m.Glass = new THREE.MeshPhysicalMaterial({
		name: "Glass",
		color: "#0b1116",
		metalness: 0.1,
		roughness: 0.03,
		transparent: true,
		opacity: 0.78,
		envMapIntensity: 1.6,
		clearcoat: 1,
		clearcoatRoughness: 0.0,
		depthWrite: false,
	});
	m.Trim = new THREE.MeshPhysicalMaterial({
		name: "Trim",
		color: "#0d0e10",
		metalness: 0.15,
		roughness: 0.32,
		clearcoat: 0.6,
		clearcoatRoughness: 0.1,
	});
	m.Carbon = new THREE.MeshPhysicalMaterial({
		name: "Carbon",
		color: "#ffffff",
		map: carbonTexture(),
		metalness: 0.25,
		roughness: 0.38,
		clearcoat: 1,
		clearcoatRoughness: 0.06,
	});
	if (!m.Carbon.map) m.Carbon.color.set("#1c1e22");
	m.Chrome = new THREE.MeshStandardMaterial({ name: "Chrome", color: "#d4d8dc", metalness: 1, roughness: 0.08 });
	m.Alloy = new THREE.MeshStandardMaterial({ name: "Alloy", color: "#9ea4aa", metalness: 0.95, roughness: 0.34 });
	m.AlloyDark = new THREE.MeshPhysicalMaterial({
		name: "AlloyDark",
		color: "#2b2f35",
		metalness: 0.85,
		roughness: 0.32,
		clearcoat: 0.6,
		clearcoatRoughness: 0.12,
	});
	m.Bronze = new THREE.MeshStandardMaterial({ name: "Bronze", color: "#76685c", metalness: 1, roughness: 0.28 });
	m.Rubber = new THREE.MeshStandardMaterial({ name: "Rubber", color: "#141516", metalness: 0, roughness: 0.88 });
	m.Brake = new THREE.MeshPhysicalMaterial({
		name: "Brake",
		color: "#c8102e",
		metalness: 0.2,
		roughness: 0.35,
		clearcoat: 1,
		clearcoatRoughness: 0.08,
	});
	m.Headlight = new THREE.MeshStandardMaterial({
		name: "Headlight",
		color: "#e8fbff",
		emissive: "#3fe6ff",
		emissiveIntensity: 4.5,
		roughness: 0.2,
		toneMapped: true,
	});
	m.Taillight = new THREE.MeshStandardMaterial({
		name: "Taillight",
		color: "#3a0204",
		emissive: "#ff0610",
		emissiveIntensity: 1.3,
		roughness: 0.25,
	});
	m.Indicator = new THREE.MeshStandardMaterial({
		name: "Indicator",
		color: "#5a2a05",
		emissive: "#ff7a14",
		emissiveIntensity: 2.4,
		roughness: 0.3,
	});
	m.Underglow = new THREE.MeshStandardMaterial({
		name: "Underglow",
		color: "#0a2a30",
		emissive: "#3fe6ff",
		emissiveIntensity: 4,
		roughness: 0.4,
	});
	for (const mat of Object.values(m)) mat.userData.kit = mat.name;
	return m;
}

export function applyPaint(materials, color, finishId) {
	const f = PAINT_FINISHES[finishId] ?? PAINT_FINISHES.metallic;
	const p = materials.Paint;
	p.color.set(color);
	p.metalness = f.metalness;
	p.roughness = f.roughness;
	p.clearcoat = f.clearcoat;
	p.clearcoatRoughness = f.clearcoatRoughness;
}

/** tint 0 = clear, 1 = limo black. */
export function applyTint(materials, tint) {
	const g = materials.Glass;
	g.opacity = 0.32 + 0.64 * tint;
	g.color.setHSL(0.56, 0.25, 0.09 - 0.07 * tint);
}

export function applyLighting(materials, state) {
	const k = state.lightIntensity;
	materials.Headlight.emissive.set(state.headlightColor);
	materials.Headlight.emissiveIntensity = 4.5 * k;
	materials.Taillight.emissiveIntensity = 1.3 * k;
	materials.Indicator.emissiveIntensity = 2.4 * k;
	materials.Underglow.emissive.set(state.underglowColor);
}
