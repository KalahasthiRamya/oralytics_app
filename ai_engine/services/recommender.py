class HybridRecommender:
    @staticmethod
    def generate_recommendations(data: dict):
        cigs = data.get('cigarettes_per_day', 5)
        drinks = data.get('drinks_per_week', 3)
        water = data.get('water_intake_l', 1.8)
        brushing = data.get('brushing_freq', 2)

        recs = []
        if brushing < 2:
            recs.append("Brush teeth twice daily with fluoride toothpaste for 2 minutes.")
        if water < 2.5:
            recs.append("Increase daily water intake to 2.5L to relieve dry mouth and flush acidic bacteria.")
        if cigs > 0:
            recs.append(f"Target reducing smoking by {min(cigs, 2)} cigarette(s)/day this week.")
            recs.append("Practice 4-7-8 deep breathing exercises during peak afternoon cravings.")
        if drinks > 0:
            recs.append("Replace evening alcoholic drinks with refreshing sparkling mint limeade.")
        
        recs.append("Maintain night brushing & mouthwash routine before sleeping.")
        recs.append("Schedule a bi-annual dental check-up & professional clean.")

        daily_plan = {
            "morning": [
                "Brush teeth with soft-bristle brush (2 minutes)",
                "Drink 500ml room-temperature water",
                "Delay first morning cigarette by at least 1 hour",
            ],
            "afternoon": [
                "Stay hydrated (Reach 1.5L water by 2 PM)",
                "Chew xylitol gum to stimulate saliva after lunch",
                "Practice 4-7-8 breathing when urge arises",
            ],
            "evening": [
                "Swap evening alcoholic drink with sparkling mocktail",
                "Floss between teeth to clean interdental space",
                "Brush teeth and rinse with antiseptic mouthwash",
                "Record daily habit log in Oralytics app",
            ]
        }

        recovery_timeline = {
            "2_weeks": [
                "Significant reduction in morning dry mouth and bad breath",
                "Improved tissue hydration and initial saliva restoration",
            ],
            "1_month": [
                "40% reduction in enamel staining progression",
                "Visibly reduced gum bleeding and improved tissue healing",
            ],
            "3_months": [
                "75% recovery in natural saliva protection & tooth enamel strength",
                "+15 to +25 point increase in Oral Health Score",
            ]
        }

        return {
            "personalized_recommendations": recs,
            "daily_health_plan": daily_plan,
            "recovery_timeline": recovery_timeline,
        }
