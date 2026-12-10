import unittest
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

    def test_predict_risk(self):
        res = self.client.post(
            "/predict/risk",
            json={"cigarettes_per_day": 6, "drinks_per_week": 4, "symptoms_count": 2},
        )
        self.assertEqual(res.status_code, 200)
        body = res.json()
        self.assertIn("overall_risk_level", body)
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
