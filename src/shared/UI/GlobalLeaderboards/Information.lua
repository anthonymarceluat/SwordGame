-- GlobalLeaderboardsInformation.lua
-- Configuration for global leaderboards UI

export type LeaderboardPage = "Donations" | "Glory" | "Wins" | "Bloxxes"

type LeaderboardInformation = {
	AllPages: { LeaderboardPage },
	StatIcons: { [LeaderboardPage]: string },
	StatColors: { [LeaderboardPage]: Color3 },
	RankColors: { Color3 },
}

local LeaderboardInformation: LeaderboardInformation = {
	-- Available leaderboard pages (order matters for display)
	-- These match the actual LeaderboardService types
	AllPages = {
		"Wins",
		"Glory",
		"Bloxxes",
		"Donations",
	},

	-- Icon asset IDs for each stat type
	StatIcons = {
		Glory = "rbxassetid://88522665355684",
		Wins = "rbxassetid://75026125859240",
		Bloxxes = "rbxassetid://113135249908805",
		Donations = "rbxassetid://117394860162142",
	},

	-- Colors for each stat type
	StatColors = {
		Glory = Color3.fromRGB(255, 157, 0), -- Orange
		Wins = Color3.fromRGB(255, 225, 2), -- Gold
		Bloxxes = Color3.fromRGB(255, 0, 60), -- Red
		Donations = Color3.fromRGB(38, 255, 38), -- Green
	},

	-- Colors for top 3 ranks (Gold, Silver, Bronze)
	RankColors = {
		Color3.fromRGB(255, 210, 73), -- 1st place - Gold
		Color3.fromRGB(182, 182, 182), -- 2nd place - Silver
		Color3.fromRGB(255, 149, 78), -- 3rd place - Bronze
	},
}

return LeaderboardInformation
