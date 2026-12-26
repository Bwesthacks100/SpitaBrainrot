--!strict
-- Pure text and visibility rules for one Store row (StoreClient draws it). tests/node/storemirror.js mirrors this file.

local StoreRow = {}

-- A bundle the server marks hidden (nothing left to add, or not for this player) is not listed, owned or not.
function StoreRow.visible(p: any): boolean
	return not (p.hidden and p.parts)
end

-- Description, then the included parts with their ownership, then the status. `why` is the text for an unavailable offer.
function StoreRow.sub(p: any, why: string): string
	local sub = p.desc
	if p.parts then
		local names = {}
		for _, part in p.parts do
			table.insert(names, if part.owned then part.name .. " (owned)" else part.name)
		end
		sub ..= "  -  includes: " .. table.concat(names, ", ")
	end
	if p.owned then
		sub ..= "  -  owned"
	elseif p.timedLeft > 0 then
		sub ..= ("  -  %d min left"):format(math.ceil(p.timedLeft / 60))
	elseif not p.available then
		sub ..= "  -  " .. why
	end
	return sub
end

return StoreRow
