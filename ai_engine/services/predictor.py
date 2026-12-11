import os
import joblib
import pandas as pd

FEATURE_COLS = [
    'cigarettes_per_day', 'smoking_years', 'drinks_per_week',
    'brushing_freq', 'flossing', 'mouthwash', 'water_intake_l',
    'sleep_hours', 'stress_level', 'age', 'symptoms_count',
]

RISK_LABELS = {
    0: "Low Risk",
    1: "Moderate Risk",
    2: "High Risk",
    3: "Critical Risk",
}

CATEGORY_LABELS = {
    0: "Excellent",
    1: "Good",
    2: "Moderate",
    3: "Critical",
}

WELLNESS_DISCLAIMER = (
    "Informational wellness estimate based on synthetic modeling; not a clinical diagnosis. "
    "Please consult a qualified dentist for professional evaluation."
)


class OralHealthPredictor:
    def __init__(self):
        models_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/models'
        score_path = os.path.join(models_dir, 'oral_score_regressor.joblib')
        risk_path = os.path.join(models_dir, 'risk_classifier.joblib')

        self.score_model = joblib.load(score_path) if os.path.exists(score_path) else None
        self.risk_model = joblib.load(risk_path) if os.path.exists(risk_path) else None

    def predict_score_and_risk(self, data: dict):
        cigs = data.get('cigarettes_per_day', 5)
        years = data.get('smoking_years', 3)
        drinks = data.get('drinks_per_week', 3)
        brushing = data.get('brushing_freq', 2)
        flossing = 1 if data.get('flossing', True) else 0
        mouthwash = 1 if data.get('mouthwash', False) else 0
        water = data.get('water_intake_l', 2.0)
        sleep = data.get('sleep_hours', 7)
        stress = data.get('stress_level', 5)
        age = data.get('age', 28)
        symptoms = data.get('symptoms_count', 1)

        row = [cigs, years, drinks, brushing, flossing, mouthwash, water, sleep, stress, age, symptoms]
        features = pd.DataFrame([row], columns=FEATURE_COLS)

        if self.score_model is not None:
            predicted_score = float(self.score_model.predict(features)[0])
        else:
            predicted_score = max(20.0, min(95.0, 100 - (cigs * 2.5) - (drinks * 1.5) + (brushing * 6) + (water * 3)))

        predicted_score = round(predicted_score, 1)

        if self.risk_model is not None:
            predicted_class = int(self.risk_model.predict(features)[0])
            category = CATEGORY_LABELS.get(predicted_class, "Moderate")
            risk_label = RISK_LABELS.get(predicted_class, "High Risk")
        else:
            # Score-threshold fallback only when risk classifier artifact is unavailable
            if predicted_score >= 90:
                category = "Excellent"
                risk_label = "Low Risk"
            elif predicted_score >= 75:
                category = "Good"
                risk_label = "Moderate Risk"
            elif predicted_score >= 50:
                category = "Moderate"
                risk_label = "High Risk"
            elif predicted_score >= 25:
                category = "Poor"
                risk_label = "Critical Risk"
            else:
                category = "Critical"
                risk_label = "Critical Risk"

        # Risk Factor Breakdown (0-100%)
        gum_risk = min(95, max(15, 20 + (symptoms * 12) + (cigs * 2)))
        stain_risk = min(95, max(10, 25 + (cigs * 4)))
        dry_mouth_risk = min(90, max(10, 15 + (drinks * 3) - int(water * 5)))
        bad_breath_risk = min(90, max(15, 20 + (cigs * 3) + (drinks * 2) - (brushing * 8)))

        return {
            "oral_health_score": predicted_score,
            "category": category,
            "overall_risk_level": risk_label,
            "model_used": bool(self.score_model is not None and self.risk_model is not None),
            "disclaimer": WELLNESS_DISCLAIMER,
            "risk_breakdown": {
                "smoking_risk": min(95, max(10, cigs * 4)),
                "alcohol_risk": min(95, max(10, drinks * 4)),
                "gum_disease_risk": gum_risk,
                "tooth_staining_risk": stain_risk,
                "dry_mouth_risk": dry_mouth_risk,
                "bad_breath_risk": bad_breath_risk,
                "oral_cancer_risk_awareness": "Low to Moderate Risk Awareness (Non-diagnostic)",
            },
        }
