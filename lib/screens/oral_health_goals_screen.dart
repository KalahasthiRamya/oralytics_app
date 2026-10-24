import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/user_provider.dart';

class OralHealthGoalsScreen extends StatefulWidget {
  const OralHealthGoalsScreen({super.key});

  @override
  State<OralHealthGoalsScreen> createState() => _OralHealthGoalsScreenState();
}

class _OralHealthGoalsScreenState extends State<OralHealthGoalsScreen> {
  bool _eliminateBadBreath = true;
  bool _preventCavities = false;
  bool _cureDryMouth = true;

  @override
  void initState() {
    super.initState();
    _loadLocalGoals();
  }

  Future<void> _loadLocalGoals() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      setState(() {
        _eliminateBadBreath = prefs.getBool('goal_bad_breath') ?? true;
        _preventCavities = prefs.getBool('goal_prevent_cavities') ?? false;
        _cureDryMouth = prefs.getBool('goal_dry_mouth') ?? true;
      });
    } catch (e) {
      debugPrint('Error loading goals: $e');
    }
  }

  Future<void> _saveLocalGoals() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('goal_bad_breath', _eliminateBadBreath);
      await prefs.setBool('goal_prevent_cavities', _preventCavities);
      await prefs.setBool('goal_dry_mouth', _cureDryMouth);
    } catch (e) {
      debugPrint('Error saving goals: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = context.watch<UserProvider>();
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Oral Health Goals'),
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'What do you want to achieve?',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Select the goals that matter most to you.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 32),
            Expanded(
              child: ListView(
                children: [
                  CheckboxListTile(
                    title: Text('Reduce Gum Bleeding', style: theme.textTheme.titleLarge),
                    value: user.wantsToReduceBleeding,
                    activeColor: theme.colorScheme.primary,
                    onChanged: (bool? value) {
                      context.read<UserProvider>().toggleReduceBleeding(value ?? false);
                    },
                    secondary: Icon(Icons.stars, color: theme.colorScheme.secondary),
                  ),
                  CheckboxListTile(
                    title: Text('Whiten Teeth naturally', style: theme.textTheme.titleLarge),
                    value: user.wantsToWhitenTeeth,
                    activeColor: theme.colorScheme.primary,
                    onChanged: (bool? value) {
                      context.read<UserProvider>().toggleWhitenTeeth(value ?? false);
                    },
                    secondary: Icon(Icons.stars, color: theme.colorScheme.secondary),
                  ),
                  CheckboxListTile(
                    title: Text('Eliminate Bad Breath', style: theme.textTheme.titleLarge),
                    value: _eliminateBadBreath,
                    activeColor: theme.colorScheme.primary,
                    onChanged: (bool? value) {
                      setState(() => _eliminateBadBreath = value ?? false);
                    },
                    secondary: Icon(Icons.stars, color: theme.colorScheme.secondary),
                  ),
                  CheckboxListTile(
                    title: Text('Prevent Cavities', style: theme.textTheme.titleLarge),
                    value: _preventCavities,
                    activeColor: theme.colorScheme.primary,
                    onChanged: (bool? value) {
                      setState(() => _preventCavities = value ?? false);
                    },
                    secondary: Icon(Icons.stars, color: theme.colorScheme.secondary),
                  ),
                  CheckboxListTile(
                    title: Text('Cure Dry Mouth', style: theme.textTheme.titleLarge),
                    value: _cureDryMouth,
                    activeColor: theme.colorScheme.primary,
                    onChanged: (bool? value) {
                      setState(() => _cureDryMouth = value ?? false);
                    },
                    secondary: Icon(Icons.stars, color: theme.colorScheme.secondary),
                  ),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                await _saveLocalGoals();
                if (context.mounted) {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Goals updated and saved successfully!')),
                  );
                }
              },
              child: const Text('Save Goals'),
            ),
          ],
        ),
      ),
    );
  }
}
