-- DataServiceShared.luau
-- Shared types and default profile template for the data system

export type PlayerStats = {
	-- General Stats
	PlayerPoints: number,
	Wins: number,
	Losses: number,
	Playtime: number, -- in seconds
	LifetimePlayerPointsEarned: number,
	PlayersBloxxed: number,
	AmountDonated: number,
	WinStreak: number,
	TopWinStreak: number,
	Glory: number, -- Most kills in a match count
}

export type TimeBasedStats = {
	Lifetime: PlayerStats,
	Monthly: PlayerStats & { MonthTimestamp: number },
	Weekly: PlayerStats & { WeekTimestamp: number },
}

export type Profile = {
	Stats: TimeBasedStats,
	SessionData: {
		SessionStartTime: number,
		LastSaveTime: number,
	},
}

-- Default stats template
local function CreateDefaultStats(): PlayerStats
	return {
		PlayerPoints = 0,
		Wins = 0,
		Losses = 0,
		Playtime = 0,
		LifetimePlayerPointsEarned = 0,
		PlayersBloxxed = 0,
		AmountDonated = 0,
		WinStreak = 0,
		TopWinStreak = 0,
		Glory = 0,
	}
end

-- Default profile template for new players
local ProfileTemplate: Profile = {
	Stats = {
		Lifetime = CreateDefaultStats(),
		Monthly = table.clone(CreateDefaultStats()) :: PlayerStats & { MonthTimestamp: number },
		Weekly = table.clone(CreateDefaultStats()) :: PlayerStats & { WeekTimestamp: number },
	},
	SessionData = {
		SessionStartTime = 0,
		LastSaveTime = 0,
	},
}

-- Add timestamps to monthly/weekly
ProfileTemplate.Stats.Monthly.MonthTimestamp = 0
ProfileTemplate.Stats.Weekly.WeekTimestamp = 0

-- Constants for time calculations
local TIME_CONSTANTS = {
	WEEK_IN_SECONDS = 604800, -- 7 days
	MONTH_IN_SECONDS = 2592000, -- 30 days (approximation)
	SAVE_INTERVAL = 60, -- Auto-save every 60 seconds
}

-- Helper functions
local DataServiceShared = {}

function DataServiceShared.GetProfileTemplate(): Profile
	-- Deep clone the template to prevent reference issues
	local template = table.clone(ProfileTemplate)
	template.Stats = {
		Lifetime = CreateDefaultStats(),
		Monthly = table.clone(CreateDefaultStats()) :: PlayerStats & { MonthTimestamp: number },
		Weekly = table.clone(CreateDefaultStats()) :: PlayerStats & { WeekTimestamp: number },
	}
	template.Stats.Monthly.MonthTimestamp = 0
	template.Stats.Weekly.WeekTimestamp = 0
	template.SessionData = {
		SessionStartTime = 0,
		LastSaveTime = 0,
	}
	return template
end

function DataServiceShared.GetTimeConstants()
	return TIME_CONSTANTS
end

-- Check if monthly stats need to be reset
function DataServiceShared.ShouldResetMonthly(lastTimestamp: number): boolean
	local currentTime = os.time()
	return (currentTime - lastTimestamp) >= TIME_CONSTANTS.MONTH_IN_SECONDS
end

-- Check if weekly stats need to be reset
function DataServiceShared.ShouldResetWeekly(lastTimestamp: number): boolean
	local currentTime = os.time()
	return (currentTime - lastTimestamp) >= TIME_CONSTANTS.WEEK_IN_SECONDS
end

-- Copy stats (for leaderboard updates)
function DataServiceShared.CopyStats(stats: PlayerStats): PlayerStats
	return {
		PlayerPoints = stats.PlayerPoints,
		Wins = stats.Wins,
		Losses = stats.Losses,
		Playtime = stats.Playtime,
		LifetimePlayerPointsEarned = stats.LifetimePlayerPointsEarned,
		PlayersBloxxed = stats.PlayersBloxxed,
		AmountDonated = stats.AmountDonated,
		WinStreak = stats.WinStreak,
		TopWinStreak = stats.TopWinStreak,
		Glory = stats.Glory,
	}
end

return DataServiceShared

