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
		return ("%d. %s  $%s/s"):format(i, pad.creature, EconomyText.fmt(pad.income))
	end
	return ("%d. (empty)"):format(i)
end

return EconomyText
