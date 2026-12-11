from fastapi import FastAPI
from pydantic import BaseModel
from typing import Optional, List, Dict, Any

from services.predictor import OralHealthPredictor
from services.recommender import HybridRecommender
from services.pattern_detector import PatternDetector
from services.chat_bot import AIChatBot

app = FastAPI(
    title="Oralytics Machine Learning & AI Engine Microservice",
    version="1.0.0",
    description="Machine Learning & AI Engine for Oralytics Application (Score Prediction, Risk Classification, Recommendations, Pattern Detection, Chatbot)"
)

predictor = OralHealthPredictor()

class UserHealthInput(BaseModel):
    cigarettes_per_day: Optional[int] = 5
    smoking_years: Optional[int] = 3
    drinks_per_week: Optional[int] = 3
    brushing_freq: Optional[int] = 2
    flossing: Optional[bool] = True
    mouthwash: Optional[bool] = False
    water_intake_l: Optional[float] = 2.0
    sleep_hours: Optional[int] = 7
    stress_level: Optional[int] = 5
    age: Optional[int] = 28
    gender: Optional[str] = "Non-binary"
    symptoms_count: Optional[int] = 1

class ChatMessageInput(BaseModel):
    message: str
    context: Optional[Dict[str, Any]] = None

@app.get("/")
def read_root():
    return {"status": "healthy", "service": "Oralytics AI & Machine Learning Engine", "version": "1.0.0"}

@app.post("/predict/oral-score")
def predict_oral_score(data: UserHealthInput):
    res = predictor.predict_score_and_risk(data.model_dump())
    return {
        "oral_health_score": res["oral_health_score"],
        "category": res["category"],
        "model_used": res["model_used"],
        "disclaimer": res["disclaimer"],
    }

@app.post("/predict/risk")
def predict_risk(data: UserHealthInput):
    res = predictor.predict_score_and_risk(data.model_dump())
    return {
        "overall_risk_level": res["overall_risk_level"],
        "risk_breakdown": res["risk_breakdown"],
        "model_used": res["model_used"],
        "disclaimer": res["disclaimer"],
    }

@app.post("/recommendations")
def get_recommendations(data: UserHealthInput):
    recs = HybridRecommender.generate_recommendations(data.model_dump())
    return {"personalized_recommendations": recs["personalized_recommendations"]}

@app.post("/daily-plan")
def get_daily_plan(data: UserHealthInput):
    plan = HybridRecommender.generate_recommendations(data.model_dump())
    return {"daily_health_plan": plan["daily_health_plan"]}

@app.post("/recovery-timeline")
def get_recovery_timeline(data: UserHealthInput):
    timeline = HybridRecommender.generate_recommendations(data.model_dump())
    return {"recovery_timeline": timeline["recovery_timeline"]}

@app.post("/weekly-summary")
def get_weekly_summary(data: UserHealthInput):
    payload = data.model_dump()
    pred = predictor.predict_score_and_risk(payload)
    patterns = PatternDetector.detect_patterns_and_summaries(
        [],
        user_data=payload,
        predicted_score=pred["oral_health_score"],
    )
    return {
        "weekly_summary": patterns["weekly_summary"],
        "habit_patterns": patterns["habit_patterns"],
        "insights": patterns["insights"],
        "disclaimer": patterns["disclaimer"],
    }

@app.post("/monthly-report")
def get_monthly_report(data: UserHealthInput):
    payload = data.model_dump()
    pred = predictor.predict_score_and_risk(payload)
    patterns = PatternDetector.detect_patterns_and_summaries(
        [],
        user_data=payload,
        predicted_score=pred["oral_health_score"],
    )
    return {
        "monthly_report": patterns["monthly_report"],
        "disclaimer": patterns["disclaimer"],
    }

@app.post("/chat")
def ai_chat(data: ChatMessageInput):
    response = AIChatBot.answer_question(data.message, data.context)
    return {"response": response}

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
