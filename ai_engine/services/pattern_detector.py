SUMMARY_DISCLAIMER = "Informational wellness summary only; not medical or dental advice."


class PatternDetector:
    @staticmethod
    def detect_patterns_and_summaries(
        history: list,
        user_data: dict = None,
        predicted_score: float = None,
    ):
        data = user_data if isinstance(user_data, dict) else {}
        cigs = max(0, int(data.get('cigarettes_per_day', 0) or 0))
        drinks = max(0, int(data.get('drinks_per_week', 0) or 0))
        water = max(0.0, float(data.get('water_intake_l', 0.0) or 0.0))
        brushing = max(0, int(data.get('brushing_freq', 0) or 0))
        flossing = bool(data.get('flossing', False))
        mouthwash = bool(data.get('mouthwash', False))
        symptoms = max(0, int(data.get('symptoms_count', 0) or 0))
        history_count = len(history) if isinstance(history, list) else 0

        score_val = (
            round(float(predicted_score), 1)
            if predicted_score is not None
            else None
        )

        if not data and history_count == 0:
            return {
                "insights": [
                    "Provide habit and assessment metrics to generate personalized oral wellness insights."
                ],
                "habit_patterns": {
                    "smoking_exposure": "Not provided",
                    "alcohol_exposure": "Not provided",
                    "brushing_routine": "Not provided",
                    "hydration_status": "Not provided",
                    "symptom_status": "Not provided",
                },
                "weekly_summary": {
                    "score_estimate": "Unavailable",
                    "smoking_trend": "No smoking metrics provided",
                    "alcohol_trend": "No alcohol metrics provided",
                    "water_intake_trend": "No hydration metrics provided",
                    "brushing_consistency": "No brushing metrics provided",
                },
                "monthly_report": {
                    "current_score_estimate": None,
                    "risk_focus_areas": [],
                    "recovery_milestones": [],
                    "suggestions": [
                        "Complete an oral health assessment to populate personalized targets."
                    ],
                },
                "disclaimer": SUMMARY_DISCLAIMER,
            }

        insights = []
        if cigs > 0:
            insights.append(
                f"Daily smoking baseline ({cigs} cigarette(s)/day) elevates gum irritation and enamel staining risk."
            )
        else:
            insights.append("Smoke-free daily baseline supports stronger gum circulation and tissue healing.")

        if drinks > 0:
            insights.append(
                f"Weekly alcohol intake ({drinks} drink(s)/week) can contribute to dry mouth and acidic enamel stress."
            )
        else:
            insights.append("Zero-alcohol baseline helps preserve salivary pH balance.")

        if water >= 2.5:
            insights.append(f"Daily hydration ({water:.1f}L/day) meets the 2.5L saliva-support target.")
        else:
            insights.append(f"Hydration ({water:.1f}L/day) is below the 2.5L daily target for dry-mouth prevention.")

        if brushing >= 2 and flossing:
            insights.append(f"Brushing {brushing}x/day with flossing maintains strong daily plaque control.")
        elif brushing >= 2:
            insights.append("Brushing meets twice-daily frequency; adding daily flossing helps protect interdental gums.")
        else:
            insights.append(f"Brushing {brushing}x/day is below the recommended 2x/day routine.")

        if symptoms > 0:
            insights.append(
                f"{symptoms} reported oral symptom(s) warrant monitoring and discussion with a licensed dentist."
            )

        smoking_exposure = (
            "Smoke-free baseline"
            if cigs == 0
            else ("Moderate daily exposure" if cigs <= 5 else "Elevated daily exposure")
        )
        alcohol_exposure = (
            "Alcohol-free baseline"
            if drinks == 0
            else ("Low-to-moderate weekly intake" if drinks <= 4 else "Elevated weekly intake")
        )
        brushing_routine = (
            "Meets recommended 2x/day guideline"
            if brushing >= 2
            else "Below recommended 2x/day brushing"
        )
        hydration_status = (
            "Adequate hydration (>= 2.5L/day)"
            if water >= 2.5
            else "Below 2.5L/day target hydration"
        )
        symptom_status = (
            "No oral symptoms reported"
            if symptoms == 0
            else f"{symptoms} oral symptom(s) reported"
        )

        hygiene_parts = [f"{brushing}x/day brushing"]
        if flossing:
            hygiene_parts.append("flossing")
        if mouthwash:
            hygiene_parts.append("mouthwash")

        risk_focus_areas = []
        if cigs > 0:
            risk_focus_areas.append(f"Tobacco reduction ({cigs}/day)")
        if drinks > 3:
            risk_focus_areas.append(f"Alcohol moderation ({drinks}/week)")
        if water < 2.5:
            risk_focus_areas.append(f"Hydration boost ({water:.1f}L/day -> 2.5L/day)")
        if brushing < 2 or not flossing:
            risk_focus_areas.append("Twice-daily brushing and interdental flossing")
        if symptoms > 0:
            risk_focus_areas.append(f"Dental checkup for {symptoms} active symptom(s)")

        suggestions = []
        if cigs > 0:
            suggestions.append(f"Work toward reducing smoking from {cigs} cigarette(s)/day.")
        if drinks > 0:
            suggestions.append("Alternate alcoholic beverages with water to protect oral hydration.")
        if water < 2.5:
            suggestions.append(f"Increase water intake from {water:.1f}L to 2.5L per day.")
        if brushing < 2:
            suggestions.append("Brush twice daily for 2 minutes with fluoride toothpaste.")
        if not flossing:
            suggestions.append("Add once-daily flossing to reduce interdental plaque.")
        if not mouthwash:
            suggestions.append("Consider adding an alcohol-free fluoride rinse.")
        if not suggestions:
            suggestions.append("Maintain your current smoke-free, hydrated, twice-daily oral hygiene routine.")

        milestones = []
        if cigs == 0:
            milestones.append("Maintain smoke-free status")
        else:
            milestones.append(f"Step down from {cigs} to {max(0, cigs - 1)} cigarette(s)/day")
        if water >= 2.5:
            milestones.append("Sustain >= 2.5L daily hydration")
        else:
            milestones.append("Reach 2.5L daily water intake")
        milestones.append("Complete routine bi-annual dental checkup")

        return {
            "insights": insights,
            "habit_patterns": {
                "smoking_exposure": smoking_exposure,
                "alcohol_exposure": alcohol_exposure,
                "brushing_routine": brushing_routine,
                "hydration_status": hydration_status,
                "symptom_status": symptom_status,
            },
            "weekly_summary": {
                "score_estimate": f"{score_val}/100" if score_val is not None else "Unavailable",
                "smoking_trend": (
                    "0 cigarettes/day reported"
                    if cigs == 0
                    else f"{cigs} cigarette(s)/day reported (~{cigs * 7}/week)"
                ),
                "alcohol_trend": (
                    "0 drinks/week reported"
                    if drinks == 0
                    else f"{drinks} drink(s)/week reported"
                ),
                "water_intake_trend": f"{water:.1f}L / day reported",
                "brushing_consistency": ", ".join(hygiene_parts),
            },
            "monthly_report": {
                "current_score_estimate": score_val,
                "risk_focus_areas": risk_focus_areas,
                "recovery_milestones": milestones,
                "suggestions": suggestions,
            },
            "disclaimer": SUMMARY_DISCLAIMER,
        }
