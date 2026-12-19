import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { defineConfig } from "vite";

const root = path.dirname(fileURLToPath(import.meta.url));
const exportDir = path.join(root, "exports");

/**
 * Dev-server endpoint the workshop posts exports to: POST /api/export?file=<name>.glb|.json|.png
 * writes the body into tools/vehicle-workshop/exports/. Only plain file names with those two
 * extensions are accepted, and nothing can be written outside that folder.
 */
function exportEndpoint() {
	return {
		name: "workshop-export-endpoint",
		configureServer(server) {
			server.middlewares.use("/api/export", (req, res) => {
				const send = (code, body) => {
					res.statusCode = code;
					res.setHeader("Content-Type", "application/json");
					res.end(JSON.stringify(body));
				};
				if (req.method !== "POST") return send(405, { error: "POST only" });
				const file = new URL(req.url, "http://localhost").searchParams.get("file") ?? "";
				if (!/^[A-Za-z0-9_.-]+\.(glb|json|png)$/.test(file) || file.includes("..")) {
					return send(400, { error: "Bad file name" });
				}
				const chunks = [];
				let size = 0;
				req.on("data", (c) => {
					size += c.length;
					if (size > 64 * 1024 * 1024) req.destroy();
					else chunks.push(c);
				});
				req.on("end", () => {
					fs.mkdirSync(exportDir, { recursive: true });
					const target = path.join(exportDir, file);
					fs.writeFileSync(target, Buffer.concat(chunks));
					send(200, { path: path.relative(path.resolve(root, "../.."), target).replaceAll("\\", "/") });
				});
			});
		},
	};
}

export default defineConfig({
	plugins: [exportEndpoint()],
	server: { port: 5178, strictPort: false },
	build: { chunkSizeWarningLimit: 1200 },
});
