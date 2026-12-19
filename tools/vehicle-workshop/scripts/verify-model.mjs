// Headless check of the procedural car: builds every option, then checks names, geometry and budget.
// Run: npm run verify
import { OPTIONS, QUALITY, DEFAULT_STATE } from "../src/vehicle/VehicleConfig.js";
import { VehicleModel } from "../src/vehicle/VehicleModel.js";

const KIT = new Set([
	"Paint", "Glass", "Trim", "Carbon", "Chrome", "Alloy", "AlloyDark", "Bronze", "Rubber", "Brake",
	"Headlight", "Taillight", "Indicator", "Underglow",
]);
const ROBLOX_MESH_LIMIT = 20000; // Roblox's per-mesh import limit
const ROBLOX_CAR_BUDGET = 20000; // whole car, provisional figure in docs/VEHICLE_ASSET_SPEC.md
let failures = 0;
const fail = (msg) => {
	failures++;
	console.error(`FAIL ${msg}`);
};

function check(model, label) {
	const seen = new Set();
	model.root.traverse((o) => {
		if (!o.isMesh || o.userData.noExport || o.parent?.userData.noExport) return;
		if (!/^[A-Za-z0-9]+__[A-Za-z]+$/.test(o.name)) fail(`${label}: bad mesh name "${o.name}"`);
		if (!KIT.has(o.material.name)) fail(`${label}: ${o.name} uses unknown material ${o.material.name}`);
		const pos = o.geometry.getAttribute("position");
		const nor = o.geometry.getAttribute("normal");
		if (!seen.has(o.geometry)) {
			seen.add(o.geometry);
			for (let i = 0; i < pos.array.length; i++) {
				if (!Number.isFinite(pos.array[i])) {
					fail(`${label}: ${o.name} has a non-finite position`);
					break;
				}
			}
			for (let i = 0; i < nor.array.length; i++) {
				if (!Number.isFinite(nor.array[i])) {
					fail(`${label}: ${o.name} has a non-finite normal`);
					break;
				}
			}
			const tris = (o.geometry.index ? o.geometry.index.count : pos.count) / 3;
			if (tris > ROBLOX_MESH_LIMIT) fail(`${label}: ${o.name} has ${tris} triangles (> ${ROBLOX_MESH_LIMIT})`);
		}
	});
	const s = model.stats();
	if (s.box.min.y < -0.02) fail(`${label}: geometry below the ground (${s.box.min.y.toFixed(3)})`);
	if (Math.abs(s.box.min.x + s.box.max.x) > 0.05) fail(`${label}: not centred in x`);
	return s;
}

const model = new VehicleModel();
for (const quality of Object.keys(QUALITY)) {
	model.update({ ...DEFAULT_STATE, quality });
	const s = check(model, `${quality}/default`);
	console.log(
		`${quality.padEnd(7)} default: ${s.meshes} meshes, ${s.triangles} tris, ${s.materials.length} materials, ` +
			`size ${s.size.x.toFixed(2)} x ${s.size.y.toFixed(2)} x ${s.size.z.toFixed(2)} studs, ` +
			`largest ${s.largest.name} (${s.largest.triangles}), built in ${model.buildTimeMs.toFixed(0)} ms`,
	);
	for (const [key, options] of Object.entries(OPTIONS)) {
		for (const opt of options) {
			model.update({ ...DEFAULT_STATE, quality, [key]: opt.id });
			const st = check(model, `${quality}/${key}=${opt.id}`);
			if (quality === "roblox") {
				console.log(`  ${key}=${opt.id}: ${st.triangles} tris`);
				if (st.triangles > ROBLOX_CAR_BUDGET) fail(`roblox/${key}=${opt.id}: ${st.triangles} tris > ${ROBLOX_CAR_BUDGET} car budget`);
			}
		}
	}
}
model.update({ ...DEFAULT_STATE, quality: "roblox" });
const budget = model.stats();
console.log("Roblox-budget triangles by slot:", budget.bySlot);
if (failures) {
	console.error(`${failures} check(s) failed`);
	process.exit(1);
}
console.log("All checks passed.");
