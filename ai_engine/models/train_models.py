import os
import joblib
import numpy as np
import pandas as pd

from sklearn.model_selection import train_test_split
from sklearn.ensemble import RandomForestRegressor, RandomForestClassifier
from sklearn.metrics import (
    mean_absolute_error, mean_squared_error, r2_score,
    accuracy_score, precision_score, recall_score, f1_score
)

import sys
sys.path.append(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from data.synthetic_dataset import generate_synthetic_data

def train_and_evaluate():
    print("Generating synthetic dataset (1,000 patient records)...")
    df = generate_synthetic_data(num_samples=1000)
    
    feature_cols = [
        'cigarettes_per_day', 'smoking_years', 'drinks_per_week',
        'brushing_freq', 'flossing', 'mouthwash', 'water_intake_l',
        'sleep_hours', 'stress_level', 'age', 'symptoms_count'
    ]
    
    X = df[feature_cols]
    y_reg = df['oral_health_score']
    y_clf = df['risk_level']
    
    X_train, X_test, y_train_reg, y_test_reg, y_train_clf, y_test_clf = train_test_split(
        X, y_reg, y_clf, test_size=0.2, random_state=42
    )
    
    # 1. Regression Model (Random Forest Regressor)
    print("\n--- Training Oral Score Regressor (Random Forest) ---")
    score_regressor = RandomForestRegressor(n_estimators=100, random_state=42)
    score_regressor.fit(X_train, y_train_reg)
    
    y_pred_reg = score_regressor.predict(X_test)
    mae = mean_absolute_error(y_test_reg, y_pred_reg)
    rmse = np.sqrt(mean_squared_error(y_test_reg, y_pred_reg))
    r2 = r2_score(y_test_reg, y_pred_reg)
    
    print(f"Regressor Performance -> MAE: {mae:.2f} | RMSE: {rmse:.2f} | R² Score: {r2:.4f}")
    
    # 2. Classification Model (Random Forest Classifier)
    print("\n--- Training Risk Level Classifier (Random Forest) ---")
    risk_classifier = RandomForestClassifier(n_estimators=100, random_state=42)
    risk_classifier.fit(X_train, y_train_clf)
    
    y_pred_clf = risk_classifier.predict(X_test)
    acc = accuracy_score(y_test_clf, y_pred_clf)
    prec = precision_score(y_test_clf, y_pred_clf, average='weighted')
    rec = recall_score(y_test_clf, y_pred_clf, average='weighted')
    f1 = f1_score(y_test_clf, y_pred_clf, average='weighted')
    
    print(f"Classifier Performance -> Accuracy: {acc*100:.2f}% | Precision: {prec:.4f} | Recall: {rec:.4f} | F1: {f1:.4f}")
    
    # Save Trained Artifacts
    output_dir = os.path.dirname(os.path.abspath(__file__))
    joblib.dump(score_regressor, os.path.join(output_dir, 'oral_score_regressor.joblib'))
    joblib.dump(risk_classifier, os.path.join(output_dir, 'risk_classifier.joblib'))
    print(f"\nSaved ML Model Artifacts to {output_dir}")

if __name__ == '__main__':
    train_and_evaluate()
