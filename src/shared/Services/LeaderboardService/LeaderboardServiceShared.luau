-- LeaderboardServiceShared.luau
-- Shared types and constants for leaderboard system

export type LeaderboardEntry = {
	UserId: number,
	Username: string,
	Value: number,
	Rank: number,
}

export type LeaderboardType = "Wins" | "Glory" | "Bloxxes" | "Donations" | "PlayerPointsEarned"
export type TimeFrame = "Lifetime" | "Monthly" | "Weekly"

local LeaderboardServiceShared = {}

-- Map stat names to leaderboard types
LeaderboardServiceShared.StatToLeaderboardMap = {
	Wins = "Wins",
	Glory = "Glory",
	PlayersBloxxed = "Bloxxes",
	AmountDonated = "Donations",
	LifetimePlayerPointsEarned = "PlayerPointsEarned",
}

-- Get the OrderedDataStore key for a leaderboard
function LeaderboardServiceShared.GetLeaderboardKey(leaderboardType: LeaderboardType, timeFrame: TimeFrame): string
	return `Leaderboard_{timeFrame}_{leaderboardType}_v1`
end

-- Get all available leaderboard types
function LeaderboardServiceShared.GetLeaderboardTypes(): { LeaderboardType }
	return { "Wins", "Glory", "Bloxxes", "Donations", "PlayerPointsEarned" }
end

-- Get all available time frames
function LeaderboardServiceShared.GetTimeFrames(): { TimeFrame }
	return { "Lifetime", "Monthly", "Weekly" }
end

return LeaderboardServiceShared

