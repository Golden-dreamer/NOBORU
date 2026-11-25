AppReleases = {}

local decode = loadlib("releasejson")
local repository = "Golden-dreamer/NOBORU"
local api = "https://api.github.com/repos/" .. repository .. "/releases"
local downloads = "https://github.com/" .. repository .. "/releases/download/"
local pageSize = 20

function AppReleases.version(tag, channel)
	if type(tag) ~= "string" then return end
	local pattern = channel == "Dev" and "^dev%-(%d+%.%d+)$" or "^(%d+%.%d+)$"
	return tonumber(tag:match(pattern))
end

local function candidate(release, channel)
	if type(release) ~= "table" or release.draft ~= false or release.prerelease ~= (channel == "Dev") then return end
	local tag = release.tag_name
	local version = AppReleases.version(tag, channel)
	if not version then return end
	if type(release.assets) ~= "table" then return end
	local name = "noboru-" .. channel:lower() .. ".vpk"
	local legacyName = "Noboru-" .. channel .. "-" .. tag .. ".vpk"
	for _, asset in ipairs(release.assets) do
		if type(asset) == "table" and (asset.name == name or asset.name == legacyName
			or (channel == "Stable" and asset.name == "Noboru.vpk"))
			and asset.state == "uploaded" and asset.browser_download_url == downloads .. tag .. "/" .. asset.name
			and type(asset.size) == "number" and asset.size >= 1000 then
			local notes = type(release.body) == "string" and release.body:gsub("\r", "") or nil
			if notes and (#notes > 700 or notes == "" or select(2, notes:gsub("\n", "")) > 8) then notes = nil end
			return {tag = tag, version = version, url = asset.browser_download_url, size = asset.size, notes = notes}
		end
	end
end

function AppReleases.check(channel, isCurrent, complete)
	local best
	local function request(page)
		local response = {}
		local link = api .. "?per_page=" .. pageSize .. "&page=" .. page
		Threads.insertTask(response, {
			Type = "StringRequest", Link = link, Table = response, Index = "body",
			Header1 = "Accept: application/vnd.github+json",
			OnError = function() if isCurrent() then complete(nil, true) end end,
			OnComplete = function()
				if not isCurrent() then return end
				if type(response.body) ~= "string" or not response.body:match("^%s*%[") then complete(nil, true); return end
				local ok, data = pcall(decode, response.body)
				if not ok or type(data) ~= "table" then complete(nil, true); return end
				for _, release in ipairs(data) do
					local item = candidate(release, channel)
					if item and (not best or item.version > best.version) then best = item end
				end
				if #data == pageSize then request(page + 1); return end
				complete(best, false)
			end
		})
	end
	request(1)
end
