import unittest
import warnings

with warnings.catch_warnings():
    warnings.filterwarnings(
        "ignore",
        message="Using `httpx` with `starlette.testclient` is deprecated",
    )
    from fastapi.testclient import TestClient

from main import app


class TestOralyticsAIEngine(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.client = TestClient(app)

    def test_health_endpoint(self):
        res = self.client.get("/")
        self.assertEqual(res.status_code, 200)
        body = res.json()
        self.assertEqual(body["status"], "healthy")

    def test_predict_oral_score(self):
        res = self.client.post(
            "/predict/oral-score",
            json={
                "cigarettes_per_day": 5,
                "smoking_years": 3,
                "drinks_per_week": 2,
                "brushing_freq": 2,
                "flossing": True,
                "mouthwash": False,
                "water_intake_l": 2.0,
                "sleep_hours": 7,
                "stress_level": 5,
                "age": 28,
                "gender": "Female",
                "symptoms_count": 1,
            },
        )
        self.assertEqual(res.status_code, 200)
        body = res.json()
        self.assertIn("oral_health_score", body)
        self.assertGreaterEqual(body["oral_health_score"], 0)
        self.assertLessEqual(body["oral_health_score"], 100)
        self.assertIn("category", body)
        self.assertTrue(body["model_used"])
        self.assertIn("not a clinical diagnosis", body["disclaimer"].lower())

    def test_predict_risk(self):
        res = self.client.post(
            "/predict/risk",
            json={"cigarettes_per_day": 6, "drinks_per_week": 4, "symptoms_count": 2},
        )
        self.assertEqual(res.status_code, 200)
        body = res.json()
        self.assertIn("overall_risk_level", body)
        self.assertTrue(body["model_used"])
        self.assertIn("not a clinical diagnosis", body["disclaimer"].lower())
        rb = body["risk_breakdown"]
        for key in [
            "smoking_risk",
            "alcohol_risk",
            "gum_disease_risk",
            "tooth_staining_risk",
            "dry_mouth_risk",
            "bad_breath_risk",
        ]:
            self.assertIn(key, rb)
            self.assertGreaterEqual(rb[key], 0)
            self.assertLessEqual(rb[key], 100)

    def test_risk_classifier_distinguishes_low_and_high_risk_profiles(self):
        low_payload = {
            "cigarettes_per_day": 0,
            "smoking_years": 0,
            "drinks_per_week": 0,
            "brushing_freq": 3,
            "flossing": True,
            "mouthwash": True,
            "water_intake_l": 3.0,
            "sleep_hours": 8,
            "stress_level": 2,
            "age": 26,
            "symptoms_count": 0,
        }
        high_payload = {
            "cigarettes_per_day": 22,
            "smoking_years": 18,
            "drinks_per_week": 16,
            "brushing_freq": 0,
            "flossing": False,
            "mouthwash": False,
            "water_intake_l": 0.6,
            "sleep_hours": 5,
            "stress_level": 9,
            "age": 55,
            "symptoms_count": 5,
        }
        low_res = self.client.post("/predict/risk", json=low_payload)
        high_res = self.client.post("/predict/risk", json=high_payload)
        self.assertEqual(low_res.status_code, 200)
        self.assertEqual(high_res.status_code, 200)
        self.assertEqual(low_res.json()["overall_risk_level"], "Low Risk")
        self.assertIn(high_res.json()["overall_risk_level"], ["High Risk", "Critical Risk"])
        self.assertNotEqual(
            low_res.json()["overall_risk_level"],
            high_res.json()["overall_risk_level"],
        )

    def test_weekly_and_monthly_summaries_adapt_to_user_input(self):
        low_payload = {
            "cigarettes_per_day": 0,
            "drinks_per_week": 0,
            "water_intake_l": 3.0,
            "brushing_freq": 2,
            "flossing": True,
            "mouthwash": True,
            "symptoms_count": 0,
        }
        high_payload = {
            "cigarettes_per_day": 15,
            "drinks_per_week": 10,
            "water_intake_l": 1.0,
            "brushing_freq": 1,
            "flossing": False,
            "mouthwash": False,
            "symptoms_count": 3,
        }

        w_low = self.client.post("/weekly-summary", json=low_payload)
        w_high = self.client.post("/weekly-summary", json=high_payload)
        self.assertEqual(w_low.status_code, 200)
        self.assertEqual(w_high.status_code, 200)
        self.assertIn("0 cigarettes/day", w_low.json()["weekly_summary"]["smoking_trend"])
        self.assertIn("15 cigarette(s)/day", w_high.json()["weekly_summary"]["smoking_trend"])
        self.assertNotEqual(w_low.json()["weekly_summary"], w_high.json()["weekly_summary"])
        self.assertNotEqual(w_low.json()["habit_patterns"], w_high.json()["habit_patterns"])
        self.assertIn("not medical or dental advice", w_low.json()["disclaimer"].lower())

        m_low = self.client.post("/monthly-report", json=low_payload)
        m_high = self.client.post("/monthly-report", json=high_payload)
        self.assertEqual(m_low.status_code, 200)
        self.assertEqual(m_high.status_code, 200)
        self.assertNotEqual(
            m_low.json()["monthly_report"]["current_score_estimate"],
            m_high.json()["monthly_report"]["current_score_estimate"],
        )
        self.assertIn("not medical or dental advice", m_high.json()["disclaimer"].lower())

    def test_recommendations_and_plan(self):
        res = self.client.post("/recommendations", json={"cigarettes_per_day": 4})
        self.assertEqual(res.status_code, 200)
        self.assertIn("personalized_recommendations", res.json())

        res_plan = self.client.post("/daily-plan", json={"cigarettes_per_day": 4})
        self.assertEqual(res_plan.status_code, 200)
        self.assertIn("daily_health_plan", res_plan.json())

    def test_ai_chat(self):
        res = self.client.post(
            "/chat",
            json={
                "message": "My gums bleed when I brush",
                "context": {"name": "Tester", "oralHealthScore": 75},
            },
        )
        self.assertEqual(res.status_code, 200)
        self.assertTrue(len(res.json()["response"]) > 20)


if __name__ == "__main__":
    unittest.main()
