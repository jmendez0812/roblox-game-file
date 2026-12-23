-- Local Studio review only. Never added to the release project.
assert(game:GetService("RunService"):IsStudio())
local assets = game:GetService("AssetService")
local tags = game:GetService("CollectionService")
local meshes = {}
local function apply(part)
	local template = meshes[part:GetAttribute("PreviewMesh")]
	if template then
		local size = part.Size
		part:ApplyMesh(template)
		part.Size = size
		part:SetAttribute("PreviewReady", true)
	end
end

tags:GetInstanceAddedSignal("LocalImportPreview"):Connect(apply)
local folder = game:GetService("ReplicatedStorage"):WaitForChild("ImportReview")
local count = 0
for _, file in folder:GetChildren() do
	local data = game:GetService("HttpService"):JSONDecode(file.Value)
	local m = assert(assets:CreateEditableMesh(), `Mesh budget at {file.Name} after {count}`)
	local verts, normals, points, directions = {}, {}, {}, {}
	for i, v in data.vertices do
		-- Undo the game assembler's half turn for Studio-imported geometry.
		local p, n = Vector3.new(-v[1], v[2], -v[3]), Vector3.new(-v[4], v[5], -v[6])
		points[p] = points[p] or m:AddVertex(p)
		directions[n] = directions[n] or m:AddNormal(n)
		verts[i], normals[i] = points[p], directions[n]
	end
	for i = 1, #data.indices, 3 do
		local a, b, c = data.indices[i] + 1, data.indices[i + 1] + 1, data.indices[i + 2] + 1
		local f = m:AddTriangle(verts[a], verts[b], verts[c])
		m:SetFaceNormals(f, { normals[a], normals[b], normals[c] })
	end
	local fixed = assets:CreateEditableMeshAsync(Content.fromObject(m), { FixedSize = true })
	m:Destroy()
	meshes[file.Name] = assets:CreateMeshPartAsync(
		Content.fromObject(fixed),
		{ CollisionFidelity = Enum.CollisionFidelity.Box }
	)
	count += 1
end
for _, part in tags:GetTagged("LocalImportPreview") do
	apply(part)
end
folder:SetAttribute("Ready", count)
print("Local GLB meshes loaded", count)
