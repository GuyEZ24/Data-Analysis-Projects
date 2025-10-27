-- FINAL PROJECT
USE maven_advanced_sql;

-- School Analysis

-- Each Decade how many schools produced MLB players
SELECT FLOOR(yearID / 10) * 10 as decade, count(DISTINCT schoolID) as num_schools
FROM schools
GROUP BY decade
ORDER BY decade;

-- Names of top 5 schools that produced the most players
SELECT sd.name_full, COUNT( DISTINCT playerID) num_players
FROM schools s LEFT JOIN school_details sd 
			   on s.schoolID = sd.schoolID
GROUP BY s.schoolID
ORDER BY num_players DESC
LIMIT 5;

-- For each decade what where the top 3 schools that produced the most players
WITH players_dec  AS (SELECT sd.name_full, COUNT( DISTINCT playerID) AS num_players,
							 FLOOR(s.yearID / 10) * 10 AS decade
					  FROM schools s LEFT JOIN school_details sd 
									 ON s.schoolID = sd.schoolID
					  GROUP BY decade,s.schoolID
					  ORDER BY num_players DESC),

ranked_schools AS(SELECT decade, name_full, num_players,
						 ROW_NUMBER() OVER (PARTITION BY decade ORDER BY num_players DESC) AS rank_school
				  FROM players_dec)

SELECT  decade, name_full, num_players
FROM ranked_schools
WHERE rank_school < 4
ORDER BY decade DESC,rank_school;

-- Salary Analysis

-- Return top 20% of teams in terms of average annual spending
WITH ts AS (SELECT teamID, yearID, SUM(salary) as total_spend
			FROM salaries
			GROUP BY teamID, yearID),

avg_pct AS (SELECT teamID, avg(total_spend) AS avg_spend,
					NTILE(5) OVER(ORDER BY avg(total_spend) DESC) percentage
			FROM ts
			GROUP BY teamID)

SELECT teamID,ROUND(avg_spend/1000000,1) AS avg_spend_millions
FROM avg_pct
WHERE percentage = 1
ORDER BY avg_spend_millions DESC;

-- For each team, show the cumulative sum of spending over the years
WITH ts AS (SELECT teamID, yearID, SUM(salary) AS total_spend
			FROM salaries
			GROUP BY teamID, yearID)

SELECT teamID, yearID, ROUND(total_spend / 1000000,1) as total_spend_millions,
		ROUND(SUM(total_spend) OVER(PARTITION BY teamID ORDER BY yearID) /1000000,1) AS cumulative_sum_millions		
FROM ts;
    
-- The first year that each teams cumulative spending surpassed 1 billion
WITH ts AS (SELECT teamID, yearID, SUM(salary) AS total_spend
			FROM salaries
			GROUP BY teamID, yearID),

cs AS (SELECT teamID, yearID,total_spend,
			SUM(total_spend) OVER(PARTITION BY teamID ORDER BY yearID) AS cumulative_sum
	   FROM ts),

cs_lag AS (SELECT *,
				  LAG(cumulative_sum) OVER(PARTITION BY teamID ORDER by yearID) as past_cumulative_sum
		   FROM cs)

SELECT teamID, yearID, ROUND(cumulative_sum/1000000000, 1) AS cumulative_sum_billions
FROM cs_lag
WHERE cumulative_sum >= 1000000000 AND  past_cumulative_sum < 1000000000;

-- Player Analysis

-- For each player calculate age at first and last game, career length
WITH dates AS (SELECT playerID,birthYear,birthMonth,birthDay,debut,finalGame,
					  CAST(CONCAT(birthYear, '-', birthMonth, '-', birthDay) AS DATE) as birth_date
			   FROM players)

SELECT playerID, 
		TIMESTAMPDIFF(YEAR,birth_date,debut) as age_debut,
        TIMESTAMPDIFF(YEAR,birth_date,finalGame) as age_final_game,
        TIMESTAMPDIFF(YEAR,debut,finalGame) as career_length
FROM dates
ORDER BY career_length DESC;


-- What team did each player play on for their starting and ending years
SELECT 	p.nameGiven,
		s.yearID AS starting_year, s.teamID AS starting_team,
        e.yearID AS ending_year, e.teamID AS ending_team
FROM	players p INNER JOIN salaries s
							ON p.playerID = s.playerID
							AND YEAR(p.debut) = s.yearID
				  INNER JOIN salaries e
							ON p.playerID = e.playerID
							AND YEAR(p.finalGame) = e.yearID;

-- How many players started and ended on the same team and also played over a decade
SELECT 	count(*) as num_of_players
FROM	players p INNER JOIN salaries s
							ON p.playerID = s.playerID
							AND YEAR(p.debut) = s.yearID
				  INNER JOIN salaries e
							ON p.playerID = e.playerID
							AND YEAR(p.finalGame) = e.yearID
WHERE s.teamID = e.teamID AND (e.yearID - s.yearID) > 10;

-- Player Comparsion Analysis

-- Which players have the same birthday 
WITH dates AS (SELECT nameGiven,
					CAST(CONCAT(birthYear, '-', birthMonth, '-', birthDay) AS DATE) as birth_date
			   FROM players)

SELECT birth_date, GROUP_CONCAT(nameGiven SEPARATOR ", ") as players
FROM dates
WHERE birth_date IS NOT NULL 
GROUP BY birth_date
ORDER BY birth_date;

-- Create a summary table that shows for each team, what percent of players bat right, left and both

SELECT s.teamID,
		ROUND((SUM(CASE WHEN p.bats = 'R' THEN 1 ELSE 0 END) / COUNT(*)) * 100,2) as percent_right,
        ROUND((SUM(CASE WHEN p.bats = 'L' THEN 1 ELSE 0 END)/ COUNT(*)) * 100,2) as percent_left,
        ROUND((SUM(CASE WHEN p.bats = 'B' THEN 1 ELSE 0 END)/ COUNT(*)) * 100,2) as percent_both
FROM players p LEFT JOIN salaries s
			   ON p.playerID = s.playerID
WHERE p.bats IS NOT NULL AND s.teamID IS NOT NULL
GROUP BY s.teamID;

-- How have average height and weight at debut game changed over the years, and whats the decade-over-decade difference
WITH avg_dec AS (SELECT FLOOR(YEAR(debut) / 10) * 10 AS decade, ROUND(AVG(weight),2) AS avg_weight, ROUND(AVG(height),2) AS avg_height
FROM players
WHERE debut IS NOT NULL
GROUP BY decade)

SELECT decade,avg_weight, avg_weight - LAG(avg_weight) OVER(ORDER by decade) AS diff_over_decade_weight,
			  avg_height, avg_weight - LAG(avg_height) OVER(ORDER by decade) AS diff_over_decade_height
FROM avg_dec;

