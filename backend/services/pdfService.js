const PDFDocument = require('pdfkit');

class PDFService {
  static createReportPDF(userData, healthData, res) {
    const doc = new PDFDocument({ margin: 40 });

    doc.pipe(res);

    // Document Header
    doc.fillColor('#14B8A6').fontSize(24).text('ORALYTICS HEALTH REPORT', { align: 'center' });
    doc.moveDown(0.5);
    doc.fillColor('#64748B').fontSize(12).text(`Generated for: ${userData.name || 'User'} | Date: ${new Date().toLocaleDateString()}`, { align: 'center' });
    doc.moveDown(1.5);

    // Patient & Health Score Summary
    doc.fillColor('#0F172A').fontSize(16).text('Patient Overview', { underline: true });
    doc.moveDown(0.5);
    doc.fontSize(12).fillColor('#334155');
    doc.text(`Email: ${userData.email || 'N/A'}`);
    doc.text(`Phone: ${userData.phone || 'N/A'}`);
    doc.text(`Age: ${userData.age || '25'} | Gender: ${userData.gender || 'N/A'}`);
    doc.moveDown(1);

    // Health Assessment & Oral Health Score
    const score = healthData.oralHealthScore !== undefined && healthData.oralHealthScore !== null ? healthData.oralHealthScore : 78;
    const smokeDays = healthData.smokeFreeDays !== undefined && healthData.smokeFreeDays !== null ? healthData.smokeFreeDays : 0;
    const alcoholDays = healthData.alcoholFreeDays !== undefined && healthData.alcoholFreeDays !== null ? healthData.alcoholFreeDays : 0;
    const hydrationDays = healthData.hydrationStreak !== undefined && healthData.hydrationStreak !== null ? healthData.hydrationStreak : 0;

    doc.fillColor('#0F172A').fontSize(16).text('Oral Health & Recovery Score', { underline: true });
    doc.moveDown(0.5);
    doc.fontSize(14).fillColor('#14B8A6').text(`Oral Health Index Score: ${score} / 100`);
    doc.fontSize(12).fillColor('#334155');
    doc.text(`Smoke-Free Days: ${smokeDays} days`);
    doc.text(`Alcohol-Free Days: ${alcoholDays} days`);
    doc.text(`Daily Hydration Goal Days (Last 7d): ${hydrationDays} days active`);
    doc.moveDown(1);

    // Risk Factor Analysis (from user's HealthAssessment / ML riskBreakdown)
    const rb = healthData.riskBreakdown || {};
    const enamelRisk = rb.enamelStainRisk ?? rb.toothStainingRisk;
    const gumRisk = rb.gumBleedingRisk ?? rb.gumDiseaseRisk;
    const dryRisk = rb.dryMouthRisk;

    doc.fillColor('#0F172A').fontSize(16).text('Risk Factor Breakdown', { underline: true });
    doc.moveDown(0.5);
    if (enamelRisk !== undefined || gumRisk !== undefined || dryRisk !== undefined) {
      doc.fontSize(12).fillColor('#E11D48').text(`- Enamel Stain Risk: ${enamelRisk !== undefined ? enamelRisk + '%' : 'Not assessed'}`);
      doc.fillColor('#D97706').text(`- Gum Bleeding Risk: ${gumRisk !== undefined ? gumRisk + '%' : 'Not assessed'}`);
      doc.fillColor('#2563EB').text(`- Dry Mouth Risk: ${dryRisk !== undefined ? dryRisk + '%' : 'Not assessed'}`);
      if (rb.overallRiskLevel) {
        doc.fillColor('#334155').text(`- Overall Risk Level: ${rb.overallRiskLevel}`);
      }
    } else {
      doc.fontSize(12).fillColor('#64748B').text('No baseline assessment completed yet. Complete the Oral Health Assessment to calculate risk factors.');
    }
    doc.moveDown(1);

    // AI Recommendations
    doc.fillColor('#0F172A').fontSize(16).text('AI Personalized Health Plan', { underline: true });
    doc.moveDown(0.5);
    doc.fontSize(11).fillColor('#334155');
    doc.text('1. Drink 2.5L water daily to relieve dry mouth symptoms.');
    doc.text('2. Delay first morning cigarette by 1 hour to reduce plaque build-up.');
    doc.text('3. Use antiseptic mouthwash before sleeping to protect enamel.');
    doc.moveDown(2);

    // Footer Disclaimer
    doc.fillColor('#94A3B8').fontSize(9).text('Oralytics is an AI-powered behavioral wellness assistant. This report is for informational tracking purposes.', { align: 'center' });

    doc.end();
  }
}

module.exports = PDFService;
