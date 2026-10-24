const AIService = require('../services/aiService');

async function testQuestions() {
  const sampleQuestions = [
    "Why are my gums bleeding?",
    "How to whiten my yellow teeth safely?",
    "What causes dry mouth and how to fix it?",
    "How to get rid of bad breath?",
    "What is the difference between plaque and tartar?",
    "I have severe toothache at night, what should I do?",
    "Why do my teeth hurt when I drink cold water?",
    "I have a strong smoking craving right now, help me!",
    "How to clean braces and Invisalign aligners?",
    "What causes mouth ulcers and canker sores?",
    "What to do for wisdom teeth pain?",
    "How to take care of dental implants?",
    "What is the best daily brushing routine?"
  ];

  const userContext = {
    name: "Ramya",
    age: "26",
    gender: "Female",
    oralHealthScore: 88,
    cigarettesLoggedToday: 0,
    drinksLoggedToday: 0,
    waterLoggedTodayLiters: 2.0,
    morningBrushedToday: true,
    nightBrushedToday: true,
    oralSymptoms: ["Bleeding gums"],
    smokeFreeDays: 14,
  };

  console.log("=================================================");
  console.log("TESTING ORALYTICS AI RESPONSES TO ALL QUESTIONS");
  console.log("=================================================\n");

  for (let i = 0; i < sampleQuestions.length; i++) {
    const q = sampleQuestions[i];
    console.log(`Q${i+1}: "${q}"`);
    const ans = await AIService.callGeminiGenerativeAI(q, userContext);
    console.log(`ANSWER:\n${ans}\n`);
    console.log("-------------------------------------------------\n");
  }
}

testQuestions().catch(console.error);
