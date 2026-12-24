--!strict
-- Pure text for the economy displays, shared by the client manager and tested through the node
-- mirror. The manager refreshes these strings from every snapshot (without rebuilding its buttons).

local EconomyText = {}

function EconomyText.fmt(n: number): string
	if n >= 1e12 then
		return ("%.2e"):format(n)
	end
	local s = tostring(math.floor(n + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

-- Short cash for creature labels: 429687 -> "429.7K", 257812500 -> "257.8M" (K, M, B, T, one
-- decimal, ".0" dropped). Under 1000 it is the rounded whole number; past 999.9T, e-notation.
local UNITS = { { 1e3, "K" }, { 1e6, "M" }, { 1e9, "B" }, { 1e12, "T" } }

function EconomyText.abbrev(n: number): string
	if n ~= n then
		return "0"
	end
	if n < 0 then
		return "-" .. EconomyText.abbrev(-n)
	end
	local whole = math.floor(n + 0.5)
	if whole < 1000 then
		return tostring(whole)
	end
	for _, u in UNITS do
		local v = math.floor(n / u[1] * 10 + 0.5) / 10
		if v < 1000 then -- 999.96K rounds to 1000.0K, so it moves on and reads 1M
			return (if v == math.floor(v) then ("%d"):format(v) else ("%.1f"):format(v)) .. u[2]
		end
	end
	return ("%.2e"):format(n)
end

function EconomyText.header(snap: { [string]: any }): string
	return ("Cash $%s  |  Base $%s/s"):format(EconomyText.fmt(snap.money or 0), EconomyText.fmt(snap.rate or 0))
end

function EconomyText.storage(snap: { [string]: any }): string
	local st = snap.storage
	return ("Stored creatures  (%d / %d)"):format(st and st.used or 0, st and st.capacity or 0)
end

function EconomyText.estimate(snap: { [string]: any }): string
	local est = snap.offline and snap.offline.estimate
	if not est then
		return ""
	end
	return ("Away for a day you would earn about $%s.\n%s"):format(EconomyText.fmt(est.perDay), est.explain)
end

function EconomyText.padLine(i: number, pad: { [string]: any }?): string
	if pad then
		return ("%d. %s  $%s/s"):format(i, pad.creature, EconomyText.abbrev(pad.income))
	end
	return ("%d. (empty)"):format(i)
end

return EconomyText
