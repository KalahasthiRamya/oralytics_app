class PatternDetector:
    @staticmethod
    def detect_patterns_and_summaries(history: list):
        # Default trend analysis
        return {
            "insights": [
                "Peak smoking hours occur post-lunch (1:30 PM - 3:00 PM) and after dinner.",
                "Weekend alcohol consumption increases dry mouth risk by 35%.",
                "Maintaining 2.5L water intake improved your recovery score by 12% over the last 14 days.",
            ],
            "habit_patterns": {
                "peak_smoking_hours": "1:30 PM - 3:00 PM",
                "peak_drinking_days": "Friday & Saturday Evenings",
                "common_triggers": ["Stress", "After meals", "Social gatherings"],
                "missed_brushing_routine": "Occasional Sunday night PM brushing",
                "hydration_status": "Low hydration before 12 PM",
            },
            "weekly_summary": {
                "score_change": "+4 points",
                "smoking_trend": "Reduced by 14 cigarettes this week",
                "alcohol_trend": "2 dry days achieved",
                "water_intake_trend": "Averaged 2.2L / day",
                "brushing_consistency": "93% (13/14 sessions completed)",
            },
            "monthly_report": {
                "health_score_trend": "Improved from 68 to 82 (+14%)",
                "improvement_percentage": "+20.5%",
                "risk_comparison": "Gum Bleeding Risk dropped from 65% to 45%",
                "recovery_milestones": ["14 Days Smoke-Free", "First Dry Weekend", "100L Water Logged"],
                "suggestions": ["Continue delaying morning cigarette", "Maintain evening mouthwash habit"]
            }
        }
