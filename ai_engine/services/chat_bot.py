import re

class AIChatBot:
    @staticmethod
    def answer_question(user_message: str, user_context: dict = None) -> str:
        if not user_message or not user_message.strip():
            return "How can I assist you with your oral health or habit recovery today?"

        msg = user_message.lower().strip()
        context = user_context or {}
        name = context.get('name', 'there')
        score = context.get('oralHealthScore', 78)
        smoke_free = context.get('smokeFreeDays', 0)
        alcohol_free = context.get('alcoholFreeDays', 0)

        # 1. Toothache / Cavity / Sensitivity / Pain
        if re.search(r'\b(pain|hurt|ache|toothache|cavity|sensitive|sensitivity|throbbing|sharp pain)\b', msg):
            return (
                f"I'm sorry you're experiencing pain, {name}. Tooth sensitivity or aching is usually caused by "
                "exposed dentin, enamel erosion (from acidic drinks or tobacco), or a deep cavity. \n\n"
                "💡 **Immediate Relief Steps:**\n"
                "1. Avoid ice-cold or scalding hot food & drinks.\n"
                "2. Rinse with warm salt water (1/2 tsp salt in 1 cup warm water) to soothe tissue.\n"
                "3. Use potassium nitrate sensitive toothpaste.\n\n"
                "⚠️ *Important:* If the pain persists over 48 hours or throbs continuously, please schedule a dentist visit for a physical exam."
            )

        # 2. Bleeding Gums / Gingivitis / Swollen Gums
        elif re.search(r'\b(bleed|bleeding|gums|gingivitis|swollen|red gums|blood)\b', msg):
            return (
                "Bleeding gums are a key sign of gingivitis or tissue inflammation, often aggravated by plaque accumulation or smoking. \n\n"
                "✨ **AI Action Plan:**\n"
                "• **Soft Brushing:** Do not stop brushing! Use a soft-bristled toothbrush at a 45-degree angle to gently clean gumlines.\n"
                "• **Interdental Clean:** Floss once daily to clean out trapped bacteria.\n"
                "• **Antiseptic Rinse:** Use an alcohol-free chlorhexidine or cetylpyridinium rinse at night.\n\n"
                "As you reduce tobacco intake, micro-vascular blood circulation improves, helping your gums heal rapidly!"
            )

        # 3. Tooth Whitening / Stains / Yellow Teeth / Coffee
        elif re.search(r'\b(whiten|whitening|stain|stains|yellow|brighten|coffee|tea|tobacco stain)\b', msg):
            return (
                "Tooth discoloration happens when tar, nicotine, coffee, or tea pigments bind to enamel micro-pores. \n\n"
                "🌟 **Oralytics AI Whitening Protocol:**\n"
                "1. **Rinse After Drinking:** Rinse your mouth with water immediately after drinking coffee or tea.\n"
                "2. **Xylitol & Straws:** Drink dark beverages using a straw to minimize front teeth contact.\n"
                "3. **Enamel Safe Paste:** Use mild whitening toothpaste with micro-polishing silica rather than abrasive charcoal pastes.\n"
                "4. **Professional Hygiene:** A bi-annual dental scaling removes stubborn calculus stains safely."
            )

        # 4. Bad Breath / Halitosis / Morning Breath
        elif re.search(r'\b(bad breath|breath|halitosis|smell|odor)\b', msg):
            return (
                "Bad breath (halitosis) originates from volatile sulfur compounds produced by anaerobic bacteria residing on the back of the tongue and gum pockets. \n\n"
                "🌿 **Fresh Breath Strategy:**\n"
                "• **Tongue Scraping:** Use a tongue scraper daily from back to front.\n"
                "• **Saliva Flow:** Hydrate with 2.5L water daily—saliva naturally flushes out odor-causing bacteria.\n"
                "• **Zinc Mouthwash:** Alcohol-free mouthwashes with zinc ions neutralize sulfur gas instantly."
            )

        # 5. Mouth Ulcers / Canker Sores / Blisters
        elif re.search(r'\b(ulcer|ulcers|canker|sore|sores|blister|tongue sore)\b', msg):
            return (
                "Mouth ulcers are non-contagious mucosal lesions triggered by stress, accidental cheek bites, vitamin deficiencies (B12, Iron, Folate), or SLS in toothpaste. \n\n"
                "🩹 **Healing Guidance:**\n"
                "1. Switch to an **SLS-Free** (Sodium Lauryl Sulfate free) toothpaste.\n"
                "2. Apply hyaluronic acid gel or warm saline rinses 3 times a day.\n"
                "3. Avoid spicy, citrus, or acidic foods while healing (typically resolves in 7-10 days)."
            )

        # 6. Smoking Cravings / Nicotine Withdrawal / Vaping
        elif re.search(r'\b(smoke|smoking|cigarette|crav|nicotine|vape|vaping|quit|urge)\b', msg):
            return (
                f"You're making great progress with {smoke_free} smoke-free day(s), {name}! When a craving strikes, remember that nicotine urges peak within 5 to 10 minutes and fade. \n\n"
                "🧘‍♂️ **Urge Surfing Technique:**\n"
                "1. **4-7-8 Deep Breathing:** Inhale through nose for 4s, hold for 7s, exhale slowly for 8s.\n"
                "2. **Hydration Swap:** Drink a cold glass of iced water or sparkling limeade.\n"
                "3. **Delay:** Tell yourself 'I will wait 10 minutes'. By then, the intensity drops by 80%."
            )

        # 7. Alcohol Reduction / Hangover Dry Mouth / Mocktails
        elif re.search(r'\b(alcohol|drink|drinking|beer|wine|liquor|hangover|mocktail)\b', msg):
            return (
                f"Awesome work logging {alcohol_free} alcohol-free day(s)! Alcohol dehydrates oral mucosa, decreases protective saliva flow, and raises acidic risk. \n\n"
                "🍹 **Recovery Substitute Tips:**\n"
                "• Swap evening drinks for cold sparkling water with fresh mint & lime slices.\n"
                "• Always drink 1 glass of water between beverages if attending social events.\n"
                "• Brush your teeth 30 minutes after drinking (avoid brushing immediately while acidic)."
            )

        # 8. Brushing / Flossing / Electric Toothbrush / Mouthwash
        elif re.search(r'\b(brush|brushing|floss|flossing|toothbrush|mouthwash|rinse|routine)\b', msg):
            return (
                "Maintaining proper oral hygiene forms 90% of cavity & gum disease prevention! \n\n"
                "🪥 **Ideal Brushing Technique:**\n"
                "• **Duration:** 2 full minutes, twice daily (AM after breakfast & PM before bed).\n"
                "• **Angle:** 45 degrees towards the gumline in gentle circular motions.\n"
                "• **Floss First:** Floss before brushing to loosen interdental food debris so fluoride penetrates deep."
            )

        # 9. Dry Mouth / Hydration / Saliva
        elif re.search(r'\b(dry mouth|dry|xerostomia|saliva|water|hydration|thirst)\b', msg):
            return (
                "Dry mouth (xerostomia) occurs when saliva production slows. Saliva contains essential minerals (calcium & phosphate) that remineralize enamel and neutralize acid. \n\n"
                "💧 **Hydration Boosters:**\n"
                "• Target **2.5 Liters** of water daily.\n"
                "• Chew sugar-free xylitol gum after meals to stimulate salivary glands.\n"
                "• Avoid alcohol-based mouthwashes that cause further drying."
            )

        # 10. Health Score / Progress / Improvement
        elif re.search(r'\b(score|rating|progress|improvement|index|rank)\b', msg):
            return (
                f"Your current Oral Health Score is **{score}/100**! \n\n"
                "📈 **How to boost your score higher:**\n"
                "1. Maintain twice-daily brushing & nightly flossing (+5 pts/week).\n"
                "2. Maintain 2.5L water intake (+3 pts/week).\n"
                "3. Continue logging smoke-free & alcohol-free days (+8 pts/week).\n\n"
                "Consistent habit tracking leads directly to rapid enamel & tissue recovery!"
            )

        # 11. Stress / Teeth Grinding / Jaw Pain (Bruxism)
        elif re.search(r'\b(stress|grind|grinding|bruxism|jaw|clench|clenching|tmd|tmj)\b', msg):
            return (
                "Teeth grinding (bruxism) and jaw clenching frequently occur during sleep or high-stress periods, wearing down enamel and causing morning jaw soreness. \n\n"
                "🧘 **Soreness Management:**\n"
                "• Practice evening jaw relaxation: Place tongue behind front teeth to un-clench.\n"
                "• Ask your dentist about a custom-fitted night guard.\n"
                "• Try a 5-minute guided meditation before sleeping."
            )

        # 12. Diet / Sugar / Soda / Coffee / Acids
        elif re.search(r'\b(food|diet|sugar|sweet|soda|coke|acid|acidic|candy|snack)\b', msg):
            return (
                "Bacterial plaque feeds on dietary sugars, converting them into enamel-dissolving acid within 20 seconds of eating! \n\n"
                "🍎 **Smart Oral Diet:**\n"
                "• Eat crunchy, high-fiber fruits & vegetables (apples, carrots, celery) that naturally clean teeth.\n"
                "• Limit sugary snacks between meals.\n"
                "• Neutralize acidity with a slice of cheese or plain yogurt after meals."
            )

        # 13. Dentist Visit / Cleaning / Checkup
        elif re.search(r'\b(dentist|appointment|clean|cleaning|scaling|checkup|exam|x-ray)\b', msg):
            return (
                "Regular professional dental checkups every 6 months are vital for detecting early enamel demineralization, calculus buildup, and soft tissue health. \n\n"
                "🩺 You can easily schedule an appointment with a verified dental specialist directly through Oralytics in the Dentist Appointment tab!"
            )

        # 14. Default Conversational Fallback
        else:
            words = [w for w in msg.split() if len(w) > 3]
            topic = f"'{words[0]}'" if words else "your query"
            return (
                f"That's an important topic regarding {topic}, {name}! As your Oralytics AI assistant, I can help you with:\n\n"
                "• 🪥 **Brushing & Flossing Techniques**\n"
                "• 🚭 **Smoking & Craving Reduction Tactics**\n"
                "• 🍹 **Alcohol Recovery Substitutes**\n"
                "• 💧 **Dry Mouth & Hydration Optimization**\n"
                "• ✨ **Tooth Whitening & Gum Care**\n\n"
                "Feel free to ask me any specific question about your symptoms, dental routines, or health goals!"
            )
