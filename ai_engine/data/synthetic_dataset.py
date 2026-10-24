import numpy as np
import pandas as pd

def generate_synthetic_data(num_samples=1000, seed=42):
    np.random.seed(seed)
    
    cigarettes_per_day = np.random.randint(0, 30, num_samples)
    smoking_years = np.random.randint(0, 30, num_samples)
    drinks_per_week = np.random.randint(0, 25, num_samples)
    
    brushing_freq = np.random.choice([0, 1, 2, 3], num_samples, p=[0.1, 0.3, 0.55, 0.05])
    flossing = np.random.choice([0, 1], num_samples, p=[0.6, 0.4])
    mouthwash = np.random.choice([0, 1], num_samples, p=[0.5, 0.5])
    
    water_intake_l = np.round(np.random.uniform(0.5, 4.0, num_samples), 1)
    sleep_hours = np.random.randint(4, 10, num_samples)
    stress_level = np.random.randint(1, 10, num_samples) # 1-10 scale
    age = np.random.randint(18, 75, num_samples)
    
    symptoms_count = np.random.randint(0, 6, num_samples)
    
    # Target 1: Oral Health Score (0-100)
    score = (
        100 
        - (cigarettes_per_day * 1.8) 
        - (smoking_years * 0.8) 
        - (drinks_per_week * 1.2) 
        + (brushing_freq * 8) 
        + (flossing * 5) 
        + (mouthwash * 4) 
        + (water_intake_l * 4) 
        - (symptoms_count * 5) 
        - (stress_level * 1.5)
    )
    oral_health_score = np.clip(score, 10, 98)
    
    # Target 2: Risk Level (0: Low, 1: Moderate, 2: High, 3: Critical)
    risk_level = []
    for s in oral_health_score:
        if s >= 80:
            risk_level.append(0) # Low
        elif s >= 60:
            risk_level.append(1) # Moderate
        elif s >= 40:
            risk_level.append(2) # High
        else:
            risk_level.append(3) # Critical

    df = pd.DataFrame({
        'cigarettes_per_day': cigarettes_per_day,
        'smoking_years': smoking_years,
        'drinks_per_week': drinks_per_week,
        'brushing_freq': brushing_freq,
        'flossing': flossing,
        'mouthwash': mouthwash,
        'water_intake_l': water_intake_l,
        'sleep_hours': sleep_hours,
        'stress_level': stress_level,
        'age': age,
        'symptoms_count': symptoms_count,
        'oral_health_score': oral_health_score,
        'risk_level': risk_level
    })
    
    return df

if __name__ == '__main__':
    df = generate_synthetic_data()
    print(f"Generated {len(df)} synthetic patient records.")
    print(df.head())
