--!strict
-- Run on a Studio client. Every title change resets the scroll timer.
local Config = require(game.ReplicatedStorage.Shared.Config)
local board = require(game.Players.LocalPlayer.PlayerScripts.Client.RankingsBoard)
local r = Config.RankingsBoard
local window = r.RankBoardHeight * r.RankBoardPixelsPerStud - r.RankBoardTitlePx
local range = Config.Social.BoardTop * r.RankBoardRowPx - window
local display = Config.Social.BoardDisplaySeconds
local pause = r.RankBoardPauseSeconds
assert(board.offsetAt(0, range) == 0 and board.offsetAt(pause, range) == 0)
assert(board.offsetAt(display - pause / 2, range) == range, "last rank must appear before rotation")
assert(board.offsetAt(pause + 1, 2 * r.RankBoardScrollPx) == r.RankBoardScrollPx, "short lists keep normal speed")
assert(board.offsetAt(display / 2, -1) == 0, "no scrolling if the rows fit")
return 4
