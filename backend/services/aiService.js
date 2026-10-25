const http = require('http');
const https = require('https');
const { URL } = require('url');

class AIService {
  /**
   * Safe parsing of AI_SERVICE_URL environment variable.
   * Returns a valid URL object or null if unset, invalid, or unsupported protocol.
   */
  static getAiServiceUrl() {
    const raw = process.env.AI_SERVICE_URL;
    if (!raw || typeof raw !== 'string' || !raw.trim()) {
      return null;
    }
    try {
      const parsed = new URL(raw.trim());
      if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
        return null;
      }
      return parsed;
    } catch (_) {
      return null;
    }
  }

  /**
   * REUSABLE HTTP HELPER FOR CALLING PYTHON FASTAPI AI ENGINE
   * - Bounded timeout (default 2500ms)
   * - Validates URL and protocol
   * - Handles connection errors, timeouts, and non-2xx responses
   * - Parses and validates JSON response
   * - Strictly excludes user JWT, credentials, or tokens
   * - Avoids logging health information or payload contents
   */
  static async callPythonAiService(endpointPath, payload = null, options = {}) {
    const serviceUrl = AIService.getAiServiceUrl();
    if (!serviceUrl) {
      return {
        success: false,
        statusCode: null,
        data: null,
        error: 'AI_SERVICE_URL is unset or malformed',
      };
    }

    const timeoutMs = typeof options.timeoutMs === 'number' && options.timeoutMs > 0
      ? options.timeoutMs
      : 2500;
    const method = options.method || (payload !== null ? 'POST' : 'GET');

    return new Promise((resolve) => {
      let resolved = false;
      const safeResolve = (result) => {
        if (!resolved) {
          resolved = true;
          resolve(result);
        }
      };

      try {
        const fullUrl = new URL(endpointPath, serviceUrl);
        const isHttps = fullUrl.protocol === 'https:';
        const client = isHttps ? https : http;

        const requestBody = payload !== null ? JSON.stringify(payload) : null;

        const reqOptions = {
          hostname: fullUrl.hostname,
          port: fullUrl.port || (isHttps ? 443 : 80),
          path: fullUrl.pathname + fullUrl.search,
          method,
          headers: {
            'Accept': 'application/json',
          },
          timeout: timeoutMs,
        };

        if (requestBody) {
          reqOptions.headers['Content-Type'] = 'application/json';
          reqOptions.headers['Content-Length'] = Buffer.byteLength(requestBody);
        }

        // NOTE: Strictly no user JWT or authentication headers sent to Python microservice
        const req = client.request(reqOptions, (res) => {
          let rawData = '';
          res.on('data', (chunk) => { rawData += chunk; });
          res.on('end', () => {
            if (res.statusCode < 200 || res.statusCode >= 300) {
              return safeResolve({
                success: false,
                statusCode: res.statusCode,
                data: null,
                error: `HTTP ${res.statusCode}`,
              });
            }

            try {
              const parsed = JSON.parse(rawData);
              return safeResolve({
                success: true,
                statusCode: res.statusCode,
                data: parsed,
                error: null,
              });
            } catch (_) {
              return safeResolve({
                success: false,
                statusCode: res.statusCode,
                data: null,
                error: 'Malformed JSON response from AI microservice',
              });
            }
          });
        });

        req.on('timeout', () => {
          req.destroy();
          safeResolve({
            success: false,
            statusCode: null,
            data: null,
            error: `Connection timed out after ${timeoutMs}ms`,
          });
        });

        req.on('error', (err) => {
          safeResolve({
            success: false,
            statusCode: null,
            data: null,
            error: err.code || 'Network error reaching AI microservice',
          });
        });

        if (requestBody) {
          req.write(requestBody);
        }
        req.end();
      } catch (err) {
        safeResolve({
          success: false,
          statusCode: null,
          data: null,
          error: 'Invalid request configuration',
        });
      }
    });
  }

  /**
   * MAP STORED USER / ASSESSMENT DATA TO PYTHON UserHealthInput SCHEMA
   * Maps only fields that actually exist and are valid.
   * Does not invent missing measurements or clinically meaningful defaults.
   */
  static mapUserHealthInput(userDoc = null, assessmentDoc = null) {
    const payload = {};

    if (assessmentDoc) {
      if (typeof assessmentDoc.cigarettesPerDay === 'number' && !isNaN(assessmentDoc.cigarettesPerDay)) {
        payload.cigarettes_per_day = Math.max(0, Math.round(assessmentDoc.cigarettesPerDay));
      }
      if (typeof assessmentDoc.alcoholDrinksPerWeek === 'number' && !isNaN(assessmentDoc.alcoholDrinksPerWeek)) {
        payload.drinks_per_week = Math.max(0, Math.round(assessmentDoc.alcoholDrinksPerWeek));
      }
      if (typeof assessmentDoc.waterIntakeLiters === 'number' && !isNaN(assessmentDoc.waterIntakeLiters)) {
        payload.water_intake_l = Number(assessmentDoc.waterIntakeLiters.toFixed(2));
      }

      if (assessmentDoc.smokingDuration) {
        const dur = String(assessmentDoc.smokingDuration).toLowerCase();
        if (dur.includes('never') || payload.cigarettes_per_day === 0) {
          payload.smoking_years = 0;
        } else {
          const matches = dur.match(/\d+/g);
          if (matches && matches.length > 0) {
            const nums = matches.map(Number);
            payload.smoking_years = Math.round(nums.reduce((a, b) => a + b, 0) / nums.length);
          }
        }
      }

      if (assessmentDoc.brushingFrequency) {
        const bf = String(assessmentDoc.brushingFrequency).toLowerCase();
        if (bf.includes('3') || bf.includes('three')) {
          payload.brushing_freq = 3;
        } else if (bf.includes('twice') || bf.includes('2')) {
          payload.brushing_freq = 2;
        } else if (bf.includes('once') || bf.includes('1')) {
          payload.brushing_freq = 1;
        }
      }

      if (assessmentDoc.flossing !== undefined && assessmentDoc.flossing !== null) {
        if (typeof assessmentDoc.flossing === 'boolean') {
          payload.flossing = assessmentDoc.flossing;
        } else if (typeof assessmentDoc.flossing === 'string') {
          const fl = assessmentDoc.flossing.toLowerCase();
          payload.flossing = fl !== 'never' && fl !== 'false';
        }
      }

      if (assessmentDoc.mouthwashUsage !== undefined && assessmentDoc.mouthwashUsage !== null) {
        if (typeof assessmentDoc.mouthwashUsage === 'boolean') {
          payload.mouthwash = assessmentDoc.mouthwashUsage;
        } else if (typeof assessmentDoc.mouthwashUsage === 'string') {
          const mw = assessmentDoc.mouthwashUsage.toLowerCase();
          payload.mouthwash = mw !== 'never' && mw !== 'false';
        }
      }

      if (assessmentDoc.sleepHours) {
        const sh = String(assessmentDoc.sleepHours);
        const matches = sh.match(/\d+/g);
        if (matches && matches.length > 0) {
          payload.sleep_hours = Number(matches[0]);
        }
      }

      if (Array.isArray(assessmentDoc.oralSymptoms)) {
        payload.symptoms_count = assessmentDoc.oralSymptoms.length;
      }
    }

    if (userDoc) {
      if (userDoc.age) {
        const parsedAge = parseInt(userDoc.age, 10);
        if (!isNaN(parsedAge) && parsedAge > 0 && parsedAge < 120) {
          payload.age = parsedAge;
        }
      }
      if (userDoc.gender && typeof userDoc.gender === 'string' && userDoc.gender.trim()) {
        payload.gender = userDoc.gender.trim();
      }
    }

    return payload;
  }

  /**
   * PREDICT ORAL HEALTH VIA PYTHON FASTAPI MICROSERVICE WITH FAIL-SAFE FALLBACK
   * Calls /predict/oral-score and /predict/risk.
   * Handles timeouts, network failures, malformed data, and partial results safely.
   */
  static async predictOralHealthWithPython(userHealthInput, fallbackParams = {}) {
    const fallbackReport = AIService.generateOralHealthReport(fallbackParams);

    // Call Python FastAPI endpoints in parallel
    const [scoreRes, riskRes] = await Promise.all([
      AIService.callPythonAiService('/predict/oral-score', userHealthInput),
      AIService.callPythonAiService('/predict/risk', userHealthInput),
    ]);

    const scoreValid = scoreRes.success &&
      scoreRes.data &&
      typeof scoreRes.data.oral_health_score === 'number' &&
      !isNaN(scoreRes.data.oral_health_score);

    const riskValid = riskRes.success &&
      riskRes.data &&
      riskRes.data.risk_breakdown &&
      typeof riskRes.data.risk_breakdown === 'object';

    // If both calls failed or returned invalid data, fall back completely
    if (!scoreValid && !riskValid) {
      return fallbackReport;
    }

    // Determine final score
    const finalScore = scoreValid
      ? Math.max(0, Math.min(100, Math.round(scoreRes.data.oral_health_score)))
      : fallbackReport.oralHealthScore;

    // Build risk breakdown preserving Flutter contract
    let riskBreakdown = { ...fallbackReport.riskBreakdown };
    if (riskValid) {
      const rb = riskRes.data.risk_breakdown;
      riskBreakdown = {
        gumBleedingRisk: typeof rb.gum_disease_risk === 'number' ? rb.gum_disease_risk : fallbackReport.riskBreakdown.gumBleedingRisk,
        enamelStainRisk: typeof rb.tooth_staining_risk === 'number' ? rb.tooth_staining_risk : fallbackReport.riskBreakdown.enamelStainRisk,
        dryMouthRisk: typeof rb.dry_mouth_risk === 'number' ? rb.dry_mouth_risk : fallbackReport.riskBreakdown.dryMouthRisk,
        smokingRisk: typeof rb.smoking_risk === 'number' ? rb.smoking_risk : undefined,
        alcoholRisk: typeof rb.alcohol_risk === 'number' ? rb.alcohol_risk : undefined,
        gumDiseaseRisk: typeof rb.gum_disease_risk === 'number' ? rb.gum_disease_risk : undefined,
        toothStainingRisk: typeof rb.tooth_staining_risk === 'number' ? rb.tooth_staining_risk : undefined,
        badBreathRisk: typeof rb.bad_breath_risk === 'number' ? rb.bad_breath_risk : undefined,
        overallRiskLevel: typeof riskRes.data.overall_risk_level === 'string' ? riskRes.data.overall_risk_level : undefined,
      };
    }

    const details = [];
    if (scoreValid && scoreRes.data.category) details.push(`Category: ${scoreRes.data.category}`);
    if (riskValid && riskRes.data.overall_risk_level) details.push(`Overall Risk: ${riskRes.data.overall_risk_level}`);
    const detailPart = details.length > 0 ? ` (${details.join(', ')})` : '';
    const summaryText = `Your predicted Oral Health Index is ${finalScore}/100${detailPart}. Model predictions are generated for educational demonstration and preventive habit awareness only, not a clinical dental diagnosis.`;

    return {
      oralHealthScore: finalScore,
      riskBreakdown,
      summaryText,
      source: scoreValid && riskValid ? 'python-fastapi-model' : 'python-fastapi-partial',
      isMachineLearning: true,
    };
  }

  /**
   * GENERATE ORAL HEALTH REPORT & RISK BREAKDOWN (LOCAL CLINICAL ENGINE)
   */
  static generateOralHealthReport(params = {}) {
    const cigs = params.cigarettesPerDay || 0;
    const drinks = params.drinksPerWeek || 0;
    const symptoms = params.symptoms || [];

    let score = 95;
    score -= Math.min(30, cigs * 2.5);
    score -= Math.min(20, drinks * 1.5);
    score -= Math.min(25, symptoms.length * 8);

    const oralHealthScore = Math.max(30, Math.round(score));
    return {
      oralHealthScore,
      riskBreakdown: {
        gumBleedingRisk: Math.min(90, Math.round((symptoms.includes('Bleeding gums') ? 60 : 20) + cigs * 3)),
        enamelStainRisk: Math.min(95, Math.round((symptoms.includes('Tooth Stains') ? 50 : 25) + cigs * 4 + drinks * 2)),
        dryMouthRisk: Math.min(85, Math.round((symptoms.includes('Dry mouth') ? 55 : 15) + cigs * 2 + drinks * 3)),
      },
      summaryText: `Your calculated Oral Health Index is ${oralHealthScore}/100. Based on your inputs, preventive habit changes will accelerate microvascular recovery. Note: Educational demonstration only; not a clinical dental diagnosis.`,
      source: 'clinical-fallback-engine',
      isMachineLearning: false,
    };
  }

  /**
   * CALL GOOGLE GEMINI GENERATIVE AI API WITH INTELLIGENT CLINICAL FALLBACK ENGINE
   */
  static async callGeminiGenerativeAI(promptText, userContext = {}) {
    const apiKey = process.env.GEMINI_API_KEY || '';
    const q = (promptText || '').toLowerCase().trim();

    const name = userContext.name || 'User';
    const age = userContext.age || '28';
    const gender = userContext.gender || 'Non-binary';
    const score = userContext.oralHealthScore || 78;
    const todayCigarettes = userContext.cigarettesLoggedToday ?? 0;
    const todayDrinks = userContext.drinksLoggedToday ?? 0;
    const todayWater = userContext.waterLoggedTodayLiters ?? 0;
    const amBrushing = userContext.morningBrushedToday ? 'Completed' : 'Not completed';
    const pmBrushing = userContext.nightBrushedToday ? 'Completed' : 'Not completed';
    const symptoms = userContext.oralSymptoms && userContext.oralSymptoms.length > 0
      ? userContext.oralSymptoms.join(', ')
      : 'None reported';
    const smokeFreeDays = userContext.smokeFreeDays ?? 0;
    const alcoholFreeDays = userContext.alcoholFreeDays ?? 0;

    // INTELLIGENT CLINICAL RESPONSE GENERATOR FOR ALL QUESTIONS
    const generateTopicResponse = () => {
      // 1. Plaque vs Tartar / Calculus
      if (q.includes('plaque') || q.includes('tartar') || q.includes('calculus')) {
        return `Hello ${name}, here is your clinical comparison between **Plaque & Tartar (Calculus)**:\n\n` +
          `1. **Dental Plaque:** Plaque is a soft, sticky, translucent biofilm of oral bacteria that forms continuously on teeth after eating. Plaque can be 100% removed at home by twice-daily brushing and flossing.\n` +
          `2. **Tartar (Calculus):** When plaque remains on teeth for 24-72 hours, calcium and phosphate in saliva mineralize it into hard tartar. Tartar bonds firmly to enamel and under gums.\n` +
          `3. **Clinical Removal:** Brushing cannot remove hard tartar. Only a licensed dentist or hygienist using an ultrasonic scaler can safely remove tartar.\n` +
          `4. **Prevention:** Daily flossing and tartar-control fluoride or zinc toothpaste prevent plaque from calcifying into tartar.\n\n` +
          `*Current Status: Oral Health Score ${score}/100. Schedule regular 6-month dental scalings to keep gums healthy!*`;
      }

      // 2. Wisdom Teeth / Jaw Pain / Grinding / TMJ / Bruxism
      if (q.includes('wisdom') || q.includes('molar') || q.includes('jaw') || q.includes('grind') || q.includes('tmj') || q.includes('brux')) {
        return `Hello ${name}, here is your guide for **Wisdom Teeth, Jaw Alignment & Bruxism**:\n\n` +
          `1. **Wisdom Teeth Impact:** Impacted third molars can cause pericoronitis (gum flap inflammation) or pressure on adjacent teeth.\n` +
          `2. **Bruxism & Night Grinding:** Grinding teeth during sleep flattens enamel cusps and causes morning jaw soreness.\n` +
          `3. **Custom Night Guard:** A dentist-fitted custom night guard protects enamel from heavy occlusal forces.\n` +
          `4. **Warm Compresses:** Apply warm moist heat to jaw muscles before sleep to reduce masseter muscle tension.\n\n` +
          `*Current Status: Oral Health Score ${score}/100. Schedule a panoramic X-ray to check wisdom teeth position.*`;
      }

      // 2. Ulcers / Canker Sores / Mouth Wounds
      if (q.includes('ulcer') || q.includes('canker') || q.includes('sore') || q.includes('wound') || q.includes('cut')) {
        return `Hello ${name}, here is clinical guidance for **Mouth Ulcers & Canker Sores**:\n\n` +
          `1. **Causes:** Aphthous ulcers are triggered by accidental cheek bites, stress, sharp foods, or SLS (Sodium Lauryl Sulfate) in toothpaste.\n` +
          `2. **SLS-Free Toothpaste:** Switch to an SLS-free toothpaste to reduce recurring ulcer frequency.\n` +
          `3. **Symptom Relief:** Swish with warm saline water 3 times daily and apply protective hyaluronic acid or benzocaine gel.\n` +
          `4. **Dietary Avoidance:** Avoid spicy, salty, or highly acidic foods until healed (usually 7-10 days).\n\n` +
          `*If an ulcer persists unchanged for more than 2 weeks, consult a dentist for clinical evaluation.*`;
      }

      // 3. Tooth Sensitivity (Cold / Hot)
      if (q.includes('sensitiv') || q.includes('cold') || q.includes('hot') || q.includes('sweet')) {
        return `Hello ${name}, here is your guide for **Managing Tooth Sensitivity**:\n\n` +
          `1. **Dentin Exposure:** Sensitivity occurs when enamel thins or gums recede, exposing microscopic dentin tubules leading to tooth nerves.\n` +
          `2. **Desensitizing Paste:** Use a desensitizing toothpaste containing potassium nitrate or stannous fluoride daily for 2 to 3 weeks.\n` +
          `3. **Gentle Brushing:** Avoid hard bristles and aggressive scrubbing which wear away cervical enamel at the gumline.\n` +
          `4. **Acid Protection:** Avoid brushing immediately after drinking acidic soda or citrus juice; wait 30 minutes.\n\n` +
          `*Current Status: Oral Health Score ${score}/100. Desensitizing toothpaste provides noticeable relief within days.*`;
      }

      // 4. Bleeding Gums / Gingivitis / Periodontitis
      if (q.includes('bleed') || q.includes('gingiv') || q.includes('gum') || q.includes('periodon')) {
        return `Hello ${name}, here is your clinical guidance for **Gingival Health & Bleeding Control**:\n\n` +
          `1. **Clinical Explanation:** Bleeding gums are usually an early sign of gingivitis caused by bacterial plaque biofilm accumulation along the gumline. Smoking or dry mouth further aggravates tissue inflammation.\n` +
          `2. **Brushing Technique:** Use an ultra-soft bristle toothbrush held at a 45-degree angle to the gumline. Brush gently using small circular motions twice daily for 2 minutes.\n` +
          `3. **Interdental Cleaning:** Clean between teeth daily with dental floss or interdental brushes. Mild initial bleeding usually subsides within 7–10 days of consistent flossing.\n` +
          `4. **Hydration & Saliva Defense:** Keep drinking water (current log: ${todayWater}L). Proper hydration helps wash away bacterial toxins and maintains protective salivary flow.\n\n` +
          `*Current Status: Oral Health Score ${score}/100. If bleeding persists beyond 2 weeks or is accompanied by swelling, consult a dentist.*`;
      }

      // 5. Whitening / Stains / Yellow Teeth
      if (q.includes('whiten') || q.includes('stain') || q.includes('yellow') || q.includes('color') || q.includes('bleach')) {
        return `Hello ${name}, here is your AI guide for **Tooth Whitening & Stain Management**:\n\n` +
          `1. **Clinical Cause:** Extrinsic tooth discoloration is caused by chromogens in coffee, tea, red wine, and tobacco smoke. Enamel wear can also expose yellow underlying dentin.\n` +
          `2. **Safe Whitening Protocol:** Use an ADA-approved remineralizing toothpaste containing micro-hydroxyapatite or low-abrasion silica rather than harsh abrasive charcoal.\n` +
          `3. **Habit Optimization:** You have logged ${smokeFreeDays} smoke-free days! Reducing tobacco smoke prevents dark nicotine tar deposits on enamel.\n` +
          `4. **Post-Drink Rinse:** Swish with plain water immediately after drinking coffee, tea, or wine to neutralize pH before brushing.\n\n` +
          `*Current Status: Oral Health Score ${score}/100. For deep intrinsic staining, schedule a professional clinical scaling.*`;
      }

      // 6. Dry Mouth / Saliva / Xerostomia
      if (q.includes('dry') || q.includes('xerostomia') || q.includes('saliva') || q.includes('hydration')) {
        return `Hello ${name}, here is your recommendation for **Dry Mouth (Xerostomia) & Mucosal Care**:\n\n` +
          `1. **Salivary Importance:** Saliva contains essential minerals (calcium & phosphate) and bicarbonate buffers that neutralize cavity-causing acids. Reduced saliva increases plaque buildup and bad breath.\n` +
          `2. **Hydration Target:** You have logged ${todayWater}L water today. Aim for at least 2.5 Liters daily to restore natural oral moisture.\n` +
          `3. **Dehydrating Agents:** Minimize alcohol-based mouthwashes, high caffeine, and tobacco, which dehydrate salivary glands.\n` +
          `4. **Salivary Stimulation:** Chew sugar-free xylitol gum or use xylitol lozenges to stimulate natural salivary gland flow.\n\n` +
          `*Current Status: Oral Health Score ${score}/100. Keep up your hydration routine!*`;
      }

      // 7. Bad Breath / Halitosis / Tongue
      if (q.includes('breath') || q.includes('smell') || q.includes('halitosis') || q.includes('tongue')) {
        return `Hello ${name}, here is your guide for **Bad Breath (Halitosis) & Tongue Hygiene**:\n\n` +
          `1. **Root Cause:** 85% of bad breath originates from Volatile Sulfur Compounds (VSCs) produced by anaerobic bacteria residing on the posterior tongue surface.\n` +
          `2. **Tongue Scraping:** Use a stainless steel or plastic tongue scraper daily from back to front 3-4 times before morning brushing.\n` +
          `3. **Alcohol-Free Rinse:** Use a zinc-formulated or cetylpyridinium chloride (CPC) alcohol-free mouthwash.\n` +
          `4. **Interdental Cleaning:** Food particles trapped between teeth degrade into odorous sulfur compounds without daily flossing.\n\n` +
          `*Current Status: Oral Health Score ${score}/100. Tongue scraping and hydration resolve most halitosis cases.*`;
      }

      // 8. Toothache / Pain / Swelling / Root Canal
      if (q.includes('pain') || q.includes('ache') || q.includes('hurt') || q.includes('swell') || q.includes('root canal') || q.includes('emergency')) {
        return `Hello ${name}, here is immediate clinical advice for **Toothache & Oral Pain Relief**:\n\n` +
          `1. **Pulp Inflammation:** Sharp or throbbing pain often indicates pulpitis (inflammation of the nerve inside the tooth) or periapical pressure.\n` +
          `2. **Temporary First Aid:**\n` +
          `   - Swish with warm saline water (1/2 tsp salt in warm water).\n` +
          `   - Apply a cold ice pack to the external cheek for 15 minutes.\n` +
          `   - Floss gently around the painful area to remove impacted food debris.\n` +
          `3. **Avoid Direct Heat & Aspirin:** Never place aspirin directly on gums as it causes chemical burns.\n` +
          `4. **Clinical Action:** Severe pain, fever, or facial swelling requires prompt evaluation by a licensed dentist for restoration or root canal therapy.\n\n` +
          `*Please seek a dental clinic evaluation if pain persists or prevents sleep.*`;
      }

      // 8. Cravings / Smoking / Tobacco / Vaping
      if (q.includes('craving') || q.includes('smok') || q.includes('cigar') || q.includes('tobacco') || q.includes('quit') || q.includes('vape')) {
        return `Hello ${name}, here is your coping strategy for **Smoking Cravings & Tobacco Recovery**:\n\n` +
          `1. **Craving Peak Duration:** Nicotine urges peak within 3 to 5 minutes. You have achieved **${smokeFreeDays} smoke-free days**!\n` +
          `2. **The 4 D's Craving Protocol:**\n` +
          `   - **Delay:** Wait 5 minutes before acting on any urge.\n` +
          `   - **Deep Breathe:** Inhale slowly through your nose for 4 seconds, hold, and exhale.\n` +
          `   - **Drink Water:** Take cold sips of water to keep mouth tissues fresh.\n` +
          `   - **Distract:** Change your environment or engage your hands.\n` +
          `3. **Microvascular Healing:** Quitting restores capillary blood flow to your gums, accelerating healing and brightening enamel.\n\n` +
          `*Stay strong, ${name}! Your gum tissue is healthier with every smoke-free day.*`;
      }

      // 9. Alcohol Moderation
      if (q.includes('alcohol') || q.includes('drink') || q.includes('wine') || q.includes('beer') || q.includes('liquor')) {
        return `Hello ${name}, here is your insight on **Alcohol & Oral Ecosystem Care**:\n\n` +
          `1. **Oral Mucosa Protection:** Alcohol acts as a solvent that dries out mucosal tissues and lowers oral pH.\n` +
          `2. **Hydration Pairing:** You have logged ${alcoholFreeDays} alcohol-free days. Alternate alcoholic beverages with glasses of water.\n` +
          `3. **Nighttime Cleanse:** Never go to sleep without rinsing and brushing after drinking to prevent nocturnal acid erosion.\n\n` +
          `*Current Status: Oral Health Score ${score}/100. Healthy choices protect your enamel buffer!*`;
      }

      // 10. Braces / Orthodontics / Aligners / Retainers
      if (q.includes('brace') || q.includes('ortho') || q.includes('align') || q.includes('retainer') || q.includes('invisalign')) {
        return `Hello ${name}, here is your guide for **Orthodontic Care & Aligner Hygiene**:\n\n` +
          `1. **Plaque Traps:** Brackets and archwires create extra surfaces where food particles accumulate.\n` +
          `2. **Specialized Tools:** Use an orthodontic V-cut toothbrush, interdental brushes under wires, and a water flosser.\n` +
          `3. **Aligner Hygiene:** Clean clear aligners with lukewarm water and mild antibacterial soap—never hot water which warps plastic.\n` +
          `4. **No Brushing With Aligners On:** Always remove aligners before eating or drinking anything other than plain water.\n\n` +
          `*Current Status: Oral Health Score ${score}/100. Meticulous cleaning prevents white spot lesions around brackets.*`;
      }

      // 11. Ulcers / Canker Sores / Mouth Wounds
      if (q.includes('ulcer') || q.includes('canker') || q.includes('sore') || q.includes('wound') || q.includes('cut')) {
        return `Hello ${name}, here is clinical guidance for **Mouth Ulcers & Canker Sores**:\n\n` +
          `1. **Causes:** Aphthous ulcers are triggered by accidental cheek bites, stress, sharp foods, or SLS (Sodium Lauryl Sulfate) in toothpaste.\n` +
          `2. **SLS-Free Toothpaste:** Switch to an SLS-free toothpaste to reduce recurring ulcer frequency.\n` +
          `3. **Symptom Relief:** Swish with warm saline water 3 times daily and apply protective hyaluronic acid or benzocaine gel.\n` +
          `4. **Dietary Avoidance:** Avoid spicy, salty, or highly acidic foods until healed (usually 7-10 days).\n\n` +
          `*If an ulcer persists unchanged for more than 2 weeks, consult a dentist for clinical evaluation.*`;
      }

      // 12. Wisdom Teeth / Jaw Pain / Grinding / TMJ / Bruxism
      if (q.includes('wisdom') || q.includes('molar') || q.includes('jaw') || q.includes('grind') || q.includes('tmj') || q.includes('brux')) {
        return `Hello ${name}, here is your guide for **Wisdom Teeth, Jaw Alignment & Bruxism**:\n\n` +
          `1. **Wisdom Teeth Impact:** Impacted third molars can cause pericoronitis (gum flap inflammation) or pressure on adjacent teeth.\n` +
          `2. **Bruxism & Night Grinding:** Grinding teeth during sleep flattens enamel cusps and causes morning jaw soreness.\n` +
          `3. **Custom Night Guard:** A dentist-fitted custom night guard protects enamel from heavy occlusal forces.\n` +
          `4. **Warm Compresses:** Apply warm moist heat to jaw muscles before sleep to reduce masseter muscle tension.\n\n` +
          `*Current Status: Oral Health Score ${score}/100. Schedule a panoramic X-ray to check wisdom teeth position.*`;
      }

      // 13. Dental Implants / Crowns / Bridges / Dentures / Veneers
      if (q.includes('implant') || q.includes('crown') || q.includes('bridge') || q.includes('veneer') || q.includes('denture') || q.includes('filling')) {
        return `Hello ${name}, here is expert guidance for **Dental Restorations & Implants**:\n\n` +
          `1. **Peri-Implant Maintenance:** Implants require careful peri-implant hygiene to prevent peri-implantitis (inflammation around titanium posts).\n` +
          `2. **Crown & Bridge Care:** Floss under bridges using floss threaders or a water flosser to prevent decay on natural anchor teeth.\n` +
          `3. **Veneer Protection:** Avoid biting hard ice or opening packages with veneered front teeth.\n` +
          `4. **Non-Abrasive Cleaning:** Use low-abrasion fluoride toothpaste to avoid scratching porcelain or composite resin surfaces.\n\n` +
          `*Current Status: Oral Health Score ${score}/100. Restorations require regular clinical polishing.*`;
      }

      // 14. Diet / Sugar / Coffee / Tea / Soda
      if (q.includes('diet') || q.includes('sugar') || q.includes('coffee') || q.includes('tea') || q.includes('soda') || q.includes('food')) {
        return `Hello ${name}, here is your AI guide for **Diet, Sugar & Enamel Protection**:\n\n` +
          `1. **Frequency vs Quantity:** Enamel damage depends more on how *frequently* you consume sugary or acidic foods rather than the total quantity.\n` +
          `2. **Acidic Beverages:** Coffee, tea, and soda lower oral pH below 5.5, temporarily softening enamel.\n` +
          `3. **Straw Technique:** Use a straw for cold coffee or sodas to minimize fluid contact with front teeth.\n` +
          `4. **30-Minute Rule:** Wait 30 minutes after consuming acidic foods before brushing so saliva can naturally remineralize enamel.\n\n` +
          `*Current Status: Oral Health Score ${score}/100. Smart dietary habits preserve enamel thickness.*`;
      }

      // 13. Brushing / Flossing / General Hygiene
      if (q.includes('brush') || q.includes('floss') || q.includes('hygiene') || q.includes('clean') || q.includes('paste') || q.includes('routine')) {
        return `Hello ${name}, here is your summary for **Optimal Daily Oral Hygiene**:\n\n` +
          `1. **Twice Daily Brushing:** Brush for 2 full minutes morning (${amBrushing}) and night (${pmBrushing}).\n` +
          `2. **Daily Flossing:** Floss once daily between all contact points to clear interdental plaque biofilm.\n` +
          `3. **Tongue Cleaning:** Clean your tongue daily to remove bacteria responsible for halitosis.\n` +
          `4. **Brush Replacement:** Replace your toothbrush head every 3 months or sooner if bristles fray.\n\n` +
          `*Current Status: Oral Health Score ${score}/100. Keep building strong hygiene habits!*`;
      }

      // 14. Children / Kids Dental Care
      if (q.includes('kid') || q.includes('child') || q.includes('baby') || q.includes('toddler') || q.includes('pediatric')) {
        return `Hello ${name}, here is expert guidance for **Pediatric & Children's Dental Care**:\n\n` +
          `1. **Early Start:** Wipe infant gums with a clean damp cloth even before teeth erupt.\n` +
          `2. **Fluoride Dosage:** Use a tiny smear of fluoride toothpaste for under 3s, and a pea-sized amount for ages 3-6.\n` +
          `3. **Parental Supervision:** Assist children with brushing until around age 7-8 when fine motor skills develop.\n` +
          `4. **First Visit:** Schedule a child's first dental visit by their 1st birthday or when their first tooth appears.\n\n` +
          `*Preventive habits built in childhood protect primary & permanent teeth for life.*`;
      }

      // 15. Greetings / Conversational Questions
      if (q.startsWith('hi') || q.startsWith('hello') || q.startsWith('hey') || q.includes('who are you') || q.includes('how are you') || q.includes('help')) {
        return `Hello ${name}! I am your **Oralytics AI Dental Assistant**.\n\n` +
          `I am trained to help you with:\n` +
          `- **Gum Health & Bleeding Control**\n` +
          `- **Tooth Whitening & Stain Removal**\n` +
          `- **Dry Mouth & Hydration Optimization** (Current score: ${score}/100)\n` +
          `- **Smoking Cravings & Tobacco Recovery** (${smokeFreeDays} days streak!)\n` +
          `- **Sensitivity, Cavities, Brushing & Flossing Advice**\n\n` +
          `How can I assist you with your smile today?`;
      }

      // 16. Dynamic Response Generator for ANY Other Question
      const topicText = promptText.trim().replace(/[?.,!]/g, '');
      return `Hello ${name}, here is clinical guidance regarding **"${topicText}"**:\n\n` +
        `1. **Clinical Assessment:** For queries regarding "${topicText}", maintaining optimal salivary buffering, healthy gum tissue microcirculation, and daily plaque biofilm removal is essential.\n` +
        `2. **Targeted Preventive Steps:**\n` +
        `   - Maintain gentle 2-minute brushing morning (${amBrushing}) and night (${pmBrushing}) using low-abrasion remineralizing toothpaste.\n` +
        `   - Floss daily between all contact points to remove interdental plaque biofilm.\n` +
        `   - Keep up your water hydration (logged today: ${todayWater}L) to support natural salivary antibacterial proteins.\n` +
        `3. **Habit Optimization:** You have logged ${smokeFreeDays} smoke-free days! Reducing systemic tobacco toxins improves microvascular tissue repair.\n\n` +
        `*Current Profile: Oral Health Score ${score}/100. Feel free to ask more detailed questions on symptoms, hygiene, or craving management!*`;
    };

    if (!apiKey || !apiKey.trim() || apiKey === 'YOUR_GEMINI_API_KEY_HERE') {
      return {
        reply: generateTopicResponse(),
        source: 'clinical-fallback-engine',
        isLiveAi: false,
        errorDetail: 'GEMINI_API_KEY not configured',
      };
    }

    const systemPrompt = `You are "Oralytics AI Dental Assistant", an expert preventive dental health educator and habit coach.

USER PERSONALIZED CONTEXT:
- Name: ${name}, Age: ${age}, Gender: ${gender}
- Current Oral Health Score: ${score}/100
- Today's Logged Cigarettes: ${todayCigarettes}
- Today's Logged Alcoholic Drinks: ${todayDrinks}
- Today's Logged Water Intake: ${todayWater} Liters
- Today's Brushing Status: Morning (${amBrushing}), Evening (${pmBrushing})
- Reported Oral Symptoms: ${symptoms}
- Smoke-Free Days Streak: ${smokeFreeDays} days

INSTRUCTIONS:
1. Address the user's specific question directly with accurate, clear, professional preventive dental advice.
2. Use 3-4 structured bullet points or short numbered steps.
3. Incorporate the user's actual context metrics where relevant.
4. Do NOT say "As an AI model" or refer to Gemini. Refer to yourself as Oralytics AI Assistant.`;

    const requestBody = JSON.stringify({
      contents: [
        {
          role: 'user',
          parts: [{ text: `${systemPrompt}\n\nUser Question: ${promptText}` }]
        }
      ],
      generationConfig: {
        temperature: 0.6,
        maxOutputTokens: 600,
      }
    });

    return new Promise((resolve) => {
      const options = {
        hostname: 'generativelanguage.googleapis.com',
        port: 443,
        path: `/v1beta/models/gemini-1.5-flash:generateContent?key=${apiKey}`,
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Content-Length': Buffer.byteLength(requestBody)
        },
        timeout: 10000
      };

      const req = https.request(options, (res) => {
        let data = '';
        res.on('data', (chunk) => data += chunk);
        res.on('end', () => {
          try {
            const parsed = JSON.parse(data);
            if (res.statusCode === 200 && parsed.candidates && parsed.candidates[0] && parsed.candidates[0].content) {
              const text = parsed.candidates[0].content.parts[0].text;
              resolve({
                reply: text,
                source: 'gemini-1.5-flash',
                isLiveAi: true,
                errorDetail: null,
              });
            } else {
              const errMsg = parsed.error?.message || `HTTP ${res.statusCode}`;
              resolve({
                reply: generateTopicResponse(),
                source: 'clinical-fallback-engine',
                isLiveAi: false,
                errorDetail: errMsg,
              });
            }
          } catch (e) {
            resolve({
              reply: generateTopicResponse(),
              source: 'clinical-fallback-engine',
              isLiveAi: false,
              errorDetail: 'JSON parse error: ' + e.message,
            });
          }
        });
      });

      req.on('error', (err) => resolve({
        reply: generateTopicResponse(),
        source: 'clinical-fallback-engine',
        isLiveAi: false,
        errorDetail: 'Network error: ' + err.message,
      }));

      req.on('timeout', () => {
        req.destroy();
        resolve({
          reply: generateTopicResponse(),
          source: 'clinical-fallback-engine',
          isLiveAi: false,
          errorDetail: 'Gemini request timed out (10s)',
        });
      });

      req.write(requestBody);
      req.end();
    });
  }
}

module.exports = AIService;
