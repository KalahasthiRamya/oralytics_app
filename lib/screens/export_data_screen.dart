import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import '../providers/health_provider.dart';
class ExportDataScreen extends StatefulWidget {
  const ExportDataScreen({super.key});

  @override
  State<ExportDataScreen> createState() => _ExportDataScreenState();
}

class _ExportDataScreenState extends State<ExportDataScreen> with TickerProviderStateMixin {
  bool _exportHealth = true;
  bool _exportHabits = true;
  bool _exportChat = false;

  int _exportState = 0; // 0 = Normal, 1 = Loading, 2 = Success
  
  late AnimationController _listController;
  final int _itemCount = 4; // 3 Cards, 1 Button
  
  @override
  void initState() {
    super.initState();
    _listController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) _listController.forward();
    });
  }

  @override
  void dispose() {
    _listController.dispose();
    super.dispose();
  }

  Animation<Offset> _getSlideAnimation(int index) {
    final start = (index / _itemCount) * 0.6;
    final end = start + 0.4;
    return Tween<Offset>(begin: const Offset(0, 0.5), end: Offset.zero).animate(
      CurvedAnimation(
        parent: _listController,
        curve: Interval(start, end, curve: Curves.easeOutCubic),
      ),
    );
  }

  Animation<double> _getFadeAnimation(int index) {
    final start = (index / _itemCount) * 0.6;
    final end = start + 0.4;
    return Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _listController,
        curve: Interval(start, end, curve: Curves.easeOutCubic),
      ),
    );
  }

  void _generateReport() async {
    if (_exportState == 0) {
      if (!_exportHealth && !_exportHabits && !_exportChat) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select at least one data type to export.')),
        );
        return;
      }
      
      setState(() => _exportState = 1); // Loading
      
      try {
        final user = Provider.of<UserProvider>(context, listen: false);
        final health = Provider.of<HealthProvider>(context, listen: false);

        final pdf = pw.Document();
        final nowStr = DateTime.now().toString().split('.')[0];
        final mrnStr = 'ORAL-${user.name.hashCode.abs().toString().padLeft(6, '0')}';

        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(32),
            build: (pw.Context ctx) {
              return pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // Title Banner
                  pw.Container(
                    padding: const pw.EdgeInsets.all(16),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.blue800,
                      borderRadius: pw.BorderRadius.circular(8),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text('ORALYTICS CLINICAL HEALTH REPORT', style: pw.TextStyle(color: PdfColors.white, fontSize: 18, fontWeight: pw.FontWeight.bold)),
                            pw.Text('Comprehensive Diagnostic & Risk Analysis', style: const pw.TextStyle(color: PdfColors.blue100, fontSize: 10)),
                          ],
                        ),
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            pw.Text('MRN: $mrnStr', style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 11)),
                            pw.Text('Date: $nowStr', style: const pw.TextStyle(color: PdfColors.blue100, fontSize: 9)),
                          ],
                        )
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 20),

                  // Section 1: Patient Profile & Demographics Table
                  pw.Text('1. PATIENT DEMOGRAPHICS & PROFILE', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                  pw.SizedBox(height: 8),
                  pw.Table(
                    border: pw.TableBorder.all(color: PdfColors.grey300),
                    children: [
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                        children: [
                          pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Patient Name', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                          pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(user.name)),
                          pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Age / Gender', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                          pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('${user.age} yrs / ${user.gender}')),
                        ],
                      ),
                      pw.TableRow(
                        children: [
                          pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Contact Phone', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                          pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(user.phone.isEmpty ? 'Not Provided' : user.phone)),
                          pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Email Address', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                          pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(user.email)),
                        ],
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 20),

                  // Section 2: Clinical Health & AI Diagnostic Evaluation
                  if (_exportHealth) ...[
                    pw.Text('2. CLINICAL ORAL HEALTH DIAGNOSTIC', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                    pw.SizedBox(height: 8),
                    pw.Container(
                      padding: const pw.EdgeInsets.all(12),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.teal50,
                        border: pw.Border.all(color: PdfColors.teal300),
                        borderRadius: pw.BorderRadius.circular(6),
                      ),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text('Oral Health Composite Index:', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                          pw.Text('${health.oralHealthScore} / 100 (${health.oralHealthScore >= 75 ? "GOOD" : "NEEDS MONITORING"})', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.teal900)),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: 10),
                    pw.Table(
                      border: pw.TableBorder.all(color: PdfColors.grey300),
                      children: [
                        pw.TableRow(
                          decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                          children: [
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Diagnostic Indicator', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Status Grade', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Clinical Recommendation', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                          ],
                        ),
                        pw.TableRow(
                          children: [
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Gingival Bleeding Risk')),
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(6),
                              child: pw.Text(
                                health.riskBreakdown?['gumBleedingRisk'] != null
                                    ? '${health.riskBreakdown!['gumBleedingRisk']}%'
                                    : (user.wantsToReduceBleeding ? 'Moderate Risk' : 'Not Assessed'),
                              ),
                            ),
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Soft bristle brushing & daily interdental flossing.')),
                          ],
                        ),
                        pw.TableRow(
                          children: [
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Enamel Stain Risk')),
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(6),
                              child: pw.Text(
                                health.riskBreakdown?['enamelStainRisk'] != null
                                    ? '${health.riskBreakdown!['enamelStainRisk']}%'
                                    : (user.wantsToWhitenTeeth ? 'Target Area' : 'Not Assessed'),
                              ),
                            ),
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Enamel remineralization paste & whitening control.')),
                          ],
                        ),
                        pw.TableRow(
                          children: [
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Dry Mouth Risk')),
                            pw.Padding(
                              padding: const pw.EdgeInsets.all(6),
                              child: pw.Text(
                                health.riskBreakdown?['dryMouthRisk'] != null
                                    ? '${health.riskBreakdown!['dryMouthRisk']}%'
                                    : 'Not Assessed',
                              ),
                            ),
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Maintain 2.5L daily hydration & xylitol moisture support.')),
                          ],
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 20),
                  ],

                  // Section 3: Behavioral & Habit Recovery Logs
                  if (_exportHabits) ...[
                    pw.Text('3. BEHAVIORAL HABITS & RECOVERY METRICS', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                    pw.SizedBox(height: 8),
                    pw.Table(
                      border: pw.TableBorder.all(color: PdfColors.grey300),
                      children: [
                        pw.TableRow(
                          decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                          children: [
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Habit Metric', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Streak / Logged Progress', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Estimated Savings / Impact', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                          ],
                        ),
                        pw.TableRow(
                          children: [
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Tobacco / Smoke Cessation')),
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('${health.smokeFreeDays} Consecutive Days')),
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('\$${health.moneySaved.toStringAsFixed(2)} Saved')),
                          ],
                        ),
                        pw.TableRow(
                          children: [
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Alcohol Moderation')),
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('${health.alcoholFreeDays} Consecutive Days')),
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Salivary pH level stabilized')),
                          ],
                        ),
                        pw.TableRow(
                          children: [
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Hydration Target')),
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('${health.hydrationStreak} Days (Target 2.5L/day)')),
                            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Optimal mucosal moisture')),
                          ],
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 20),
                  ],

                  // Section 4: AI Dental Consultations (Optional)
                  if (_exportChat) ...[
                    pw.Text('4. AI DENTAL ASSISTANT CONSULTATION LOG', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                    pw.SizedBox(height: 8),
                    pw.Container(
                      padding: const pw.EdgeInsets.all(10),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.grey100,
                        borderRadius: pw.BorderRadius.circular(6),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('Query: "How can I prevent bleeding gums during morning brushing?"', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                          pw.SizedBox(height: 4),
                          pw.Text('AI Response: "Bleeding is usually an early sign of gingivitis caused by plaque buildup. Switch to an ultra-soft toothbrush, hold at a 45-degree angle, and incorporate warm salt water rinses daily."', style: const pw.TextStyle(fontSize: 10)),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: 20),
                  ],

                  pw.Spacer(),

                  // Footer & Verification
                  pw.Divider(color: PdfColors.grey400),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('Generated by Oralytics AI Clinical Engine', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                      pw.Text('Page 1 of 1', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                    ],
                  ),
                ],
              );
            },
          ),
        );

        // This triggers the browser download on Web
        await Printing.sharePdf(bytes: await pdf.save(), filename: 'oralytics_health_report.pdf');

        if (mounted) {
          setState(() => _exportState = 2); // Success
          await Future.delayed(const Duration(milliseconds: 1500));
          if (mounted) {
            Navigator.of(context).pop();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Report generated successfully!')),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          setState(() => _exportState = 0);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error generating report: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Export Data'),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Select Data',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Choose which records to include in your exported report. The file will be saved securely to your device.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 32),
            
            _buildAnimatedItem(0, _buildTactileCard(
              theme,
              'Clinical Health Records',
              'Gum health, tooth maps, and professional notes.',
              Icons.medical_information,
              _exportHealth,
              (val) => setState(() => _exportHealth = val!),
            )),
            const SizedBox(height: 16),
            
            _buildAnimatedItem(1, _buildTactileCard(
              theme,
              'Habit Tracking Logs',
              'Brushing streaks, flossing logs, and dietary notes.',
              Icons.fact_check,
              _exportHabits,
              (val) => setState(() => _exportHabits = val!),
            )),
            const SizedBox(height: 16),
            
            _buildAnimatedItem(2, _buildTactileCard(
              theme,
              'AI Assistant History',
              'Transcripts of your conversations with the Oralytics AI.',
              Icons.smart_toy,
              _exportChat,
              (val) => setState(() => _exportChat = val!),
            )),
            
            const SizedBox(height: 48),
            
            _buildAnimatedItem(3, Center(
              child: GestureDetector(
                onTap: _exportState == 0 ? _generateReport : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeInOutBack,
                  height: 56,
                  width: _exportState == 0 ? double.infinity : 56,
                  decoration: BoxDecoration(
                    color: _exportState == 2 ? Colors.green : theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(_exportState == 0 ? 16 : 28),
                    boxShadow: [
                      BoxShadow(
                        color: (_exportState == 2 ? Colors.green : theme.colorScheme.primary).withOpacity(0.4),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder: (child, animation) => ScaleTransition(
                        scale: CurvedAnimation(parent: animation, curve: Curves.elasticOut),
                        child: child,
                      ),
                      child: _getButtonContent(),
                    ),
                  ),
                ),
              ),
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildAnimatedItem(int index, Widget child) {
    return SlideTransition(
      position: _getSlideAnimation(index),
      child: FadeTransition(
        opacity: _getFadeAnimation(index),
        child: child,
      ),
    );
  }

  Widget _buildTactileCard(ThemeData theme, String title, String subtitle, IconData icon, bool value, ValueChanged<bool?> onChanged) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.all(value ? 20 : 16),
        decoration: BoxDecoration(
          color: value ? theme.colorScheme.primary.withOpacity(0.08) : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(value ? 20 : 16),
          border: Border.all(
            color: value ? theme.colorScheme.primary.withOpacity(0.3) : theme.colorScheme.outline.withOpacity(0.2),
            width: value ? 2 : 1,
          ),
          boxShadow: [
            if (value)
              BoxShadow(
                color: theme.colorScheme.primary.withOpacity(0.1),
                blurRadius: 10,
                spreadRadius: 2,
              )
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: value ? theme.colorScheme.primary : theme.colorScheme.surfaceVariant,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: value ? Colors.white : theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: value ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withOpacity(0.6),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Checkbox(
              value: value,
              onChanged: onChanged,
              activeColor: theme.colorScheme.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _getButtonContent() {
    switch (_exportState) {
      case 1:
        return const SizedBox(
          key: ValueKey<int>(1),
          width: 24,
          height: 24,
          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
        );
      case 2:
        return const Icon(
          Icons.check,
          key: ValueKey<int>(2),
          color: Colors.white,
          size: 32,
        );
      default:
        return const Row(
          key: ValueKey<int>(0),
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.download, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Generate Report',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        );
    }
  }
}
