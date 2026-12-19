import * as THREE from "three";
import { CameraControls } from "./controls/CameraControls.js";
import { exportVehicle, saveExport } from "./export/GLBExporter.js";
import { SceneManager } from "./scene/SceneManager.js";
import { CustomizationUI } from "./ui/CustomizationUI.js";
import { DEFAULT_STATE, VEHICLE } from "./vehicle/VehicleConfig.js";
import { VehicleModel } from "./vehicle/VehicleModel.js";
import "./styles.css";

const $ = (sel) => document.querySelector(sel);

const studio = new SceneManager($("#viewport"));
const car = new VehicleModel();
car.update(DEFAULT_STATE);
studio.turntable.add(car.root);
const cam = new CameraControls(studio.camera, studio.renderer.domElement, studio.turntable);
studio.resize();
cam.setView("reset", false);

const sceneState = { backdrop: "light", ao: true, bloom: true };
studio.setEffects(sceneState);

const ui = new CustomizationUI($("#panel-body"), {
	state: car.state,
	scene: sceneState,
	onChange(patch) {
		if (car.update(patch)) refreshStats();
	},
	onScene(patch) {
		Object.assign(sceneState, patch);
		if (patch.backdrop) studio.setBackdrop(patch.backdrop);
		studio.setEffects(sceneState);
		document.body.dataset.backdrop = sceneState.backdrop;
	},
});

// ---- View toolbar -------------------------------------------------------------------------------
for (const b of document.querySelectorAll("[data-view]")) {
	b.addEventListener("click", () => cam.setView(b.dataset.view));
}
const spinBtn = $("#spin");
function setSpin(on) {
	cam.setSpinning(on);
	spinBtn.classList.toggle("active", on);
	spinBtn.setAttribute("aria-pressed", String(on));
	spinBtn.querySelector("span").textContent = on ? "Pause" : "Turntable";
}
spinBtn.addEventListener("click", () => setSpin(!cam.spinning));
$("#reset-turntable").addEventListener("click", () => {
	studio.turntable.rotation.y = 0;
	cam.setView("reset");
});
$("#reset-car").addEventListener("click", () => {
	car.update(DEFAULT_STATE);
	ui.load(car.state);
	refreshStats();
});
window.addEventListener("keydown", (e) => {
	if (e.target instanceof HTMLInputElement || e.target instanceof HTMLSelectElement) return;
	const keys = { 1: "front", 2: "rear", 3: "left", 4: "right", 5: "top", 0: "reset" };
	if (keys[e.key]) cam.setView(keys[e.key]);
	if (e.key === " " && !(e.target instanceof HTMLButtonElement)) {
		e.preventDefault();
		setSpin(!cam.spinning);
	}
});

// ---- Stats + export ----------------------------------------------------------------------------
function refreshStats() {
	const s = car.stats();
	$("#stat-meshes").textContent = s.meshes;
	$("#stat-tris").textContent = s.triangles.toLocaleString();
	$("#stat-mats").textContent = s.materials.length;
	$("#stat-size").textContent = `${s.size.x.toFixed(1)} × ${s.size.y.toFixed(1)} × ${s.size.z.toFixed(1)}`;
}
refreshStats();

const exportBtn = $("#export");
const exportOut = $("#export-result");
exportBtn.addEventListener("click", async () => {
	exportBtn.disabled = true;
	exportOut.className = "export-result busy";
	exportOut.textContent = "Exporting…";
	try {
		const mode = $("#export-mode").value;
		const { glb, summary } = await exportVehicle(car, { mode });
		const base = `${VEHICLE.id}_${mode}_${car.state.quality}`;
		const saved = await saveExport(base, glb, summary);
		renderExport(summary, saved, base);
		window.__lastExport = { summary, saved };
	} catch (err) {
		console.error(err);
		exportOut.className = "export-result error";
		exportOut.textContent = `Export failed: ${err.message ?? err}`;
	} finally {
		exportBtn.disabled = false;
	}
});

function renderExport(s, saved, base) {
	exportOut.className = `export-result ${s.roundTrip.ok ? "ok" : "error"}`;
	const where = saved.saved
		? saved.paths.map((p) => `<code>${p}</code>`).join("<br>")
		: `Downloaded <code>${base}.glb</code> (dev server not reachable)`;
	exportOut.innerHTML = `
		<div class="export-title">${s.roundTrip.ok ? "Exported and re-loaded" : "Re-load check failed"}</div>
		<dl>
			<dt>Meshes</dt><dd>${s.meshes}</dd>
			<dt>Triangles</dt><dd>${s.triangles.toLocaleString()}</dd>
			<dt>Largest mesh</dt><dd>${s.largestMesh.name} (${s.largestMesh.triangles.toLocaleString()})</dd>
			<dt>Materials</dt><dd>${s.materials.length}</dd>
			<dt>Size</dt><dd>${s.sizeStuds.x} × ${s.sizeStuds.y} × ${s.sizeStuds.z} studs</dd>
			<dt>File</dt><dd>${(s.bytes / 1024).toFixed(0)} KB</dd>
		</dl>
		<div class="export-path">${where}</div>`;
}

// ---- Part inspector: click a part to see its name, slot and triangle count ----------------------
const raycaster = new THREE.Raycaster();
const pointer = new THREE.Vector2();
const tip = $("#inspect");
const canvas = studio.renderer.domElement;
let down = null;
canvas.addEventListener("pointerdown", (e) => (down = [e.clientX, e.clientY]));
canvas.addEventListener("pointerup", (e) => {
	if (!down || e.button !== 0 || Math.hypot(e.clientX - down[0], e.clientY - down[1]) > 4) return;
	const rect = canvas.getBoundingClientRect();
	pointer.set(((e.clientX - rect.left) / rect.width) * 2 - 1, -((e.clientY - rect.top) / rect.height) * 2 + 1);
	raycaster.setFromCamera(pointer, studio.camera);
	const hit = raycaster
		.intersectObject(car.root, true)
		.find((h) => h.object.isMesh && h.object.visible && !h.object.parent?.userData.noExport);
	if (!hit) {
		tip.hidden = true;
		return;
	}
	const o = hit.object;
	const g = o.geometry;
	const tris = (g.index ? g.index.count : g.getAttribute("position").count) / 3;
	const where = [o.userData.slot, o.userData.corner].filter(Boolean).join(" · ");
	tip.innerHTML = `<b>${o.name}</b><span>${where} · ${tris.toLocaleString()} tris</span>`;
	tip.style.left = `${e.clientX - rect.left + 14}px`;
	tip.style.top = `${e.clientY - rect.top + 14}px`;
	tip.hidden = false;
});

// ---- Reference gallery -------------------------------------------------------------------------
const refs = import.meta.glob("../reference/*.{jpg,jpeg,png,webp}", { eager: true, query: "?url", import: "default" });
const gallery = $("#refs");
const viewer = $("#ref-viewer");
for (const url of Object.values(refs)) {
	const img = document.createElement("img");
	img.src = url;
	img.alt = "Reference image";
	img.loading = "lazy";
	img.addEventListener("click", () => {
		const big = document.createElement("img");
		big.src = url;
		big.alt = "Reference image, enlarged";
		viewer.replaceChildren(big);
		viewer.showModal();
	});
	gallery.append(img);
}
viewer.addEventListener("click", () => viewer.close());
$("#toggle-refs").addEventListener("click", () => gallery.classList.toggle("open"));

// ---- Loop --------------------------------------------------------------------------------------
const clock = new THREE.Clock();
function frame() {
	const dt = Math.min(clock.getDelta(), 0.05);
	cam.update(dt);
	studio.render();
	requestAnimationFrame(frame);
}
frame();

/** Renders the current view at the given size and saves it to exports/<name>.png (dev server). */
async function snapshot(name, width = 1600, height = 1000) {
	const { renderer, camera, composer } = studio;
	const prev = { w: renderer.domElement.clientWidth, h: renderer.domElement.clientHeight, ratio: renderer.getPixelRatio() };
	renderer.setPixelRatio(1);
	renderer.setSize(width, height, false);
	composer.setSize(width, height);
	camera.aspect = width / height;
	camera.updateProjectionMatrix();
	studio.render();
	const blob = await new Promise((r) => renderer.domElement.toBlob(r, "image/png"));
	renderer.setPixelRatio(prev.ratio);
	studio.resize();
	const res = await fetch(`/api/export?file=${encodeURIComponent(name)}.png`, { method: "POST", body: blob });
	return res.json();
}

// Handle for scripted QA from the browser console.
window.__workshop = { studio, car, cam, ui, setSpin, exportVehicle, snapshot };
