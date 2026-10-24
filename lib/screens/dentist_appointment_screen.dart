import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/responsive_layout.dart';
import '../widgets/responsive_card.dart';

class DentistAppointmentScreen extends StatefulWidget {
  const DentistAppointmentScreen({super.key});

  @override
  State<DentistAppointmentScreen> createState() => _DentistAppointmentScreenState();
}

class _DentistAppointmentScreenState extends State<DentistAppointmentScreen> {
  int _selectedDoctorIndex = 0;
  int _selectedDateIndex = 0;
  int _selectedTimeIndex = -1;
  bool _isBooked = false;
  String _bookedDoctor = '';
  String _bookedDate = '';
  String _bookedTime = '';

  final List<Map<String, dynamic>> _doctors = [
    {
      'name': 'Dr. Sarah Jenkins',
      'specialty': 'General Dentist & Preventive Care',
      'rating': '4.9 ★',
      'location': 'Oralytics Central Clinic, Suite 402',
      'dates': ['Mon 12', 'Tue 13', 'Wed 14', 'Thu 15'],
      'times': ['08:30 AM', '10:00 AM', '01:30 PM', '03:00 PM'],
    },
    {
      'name': 'Dr. Michael Chen',
      'specialty': 'Orthodontist & Aligner Specialist',
      'rating': '4.8 ★',
      'location': 'Dental Wellness Center, Bay 12',
      'dates': ['Tue 13', 'Thu 15', 'Fri 16', 'Sat 17'],
      'times': ['09:15 AM', '11:30 AM', '02:00 PM', '04:30 PM', '05:15 PM'],
    },
    {
      'name': 'Dr. Emily Stone',
      'specialty': 'Periodontist & Gum Specialist',
      'rating': '4.9 ★',
      'location': 'Clinical Periodontics Wing, Floor 2',
      'dates': ['Wed 14', 'Fri 16', 'Sat 17', 'Sun 18'],
      'times': ['10:00 AM', '12:00 PM', '03:30 PM', '05:00 PM'],
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadSavedAppointment();
  }

  Future<void> _loadSavedAppointment() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isBooked = prefs.getBool('appointment_is_booked') ?? false;
      _bookedDoctor = prefs.getString('appointment_doctor') ?? '';
      _bookedDate = prefs.getString('appointment_date') ?? '';
      _bookedTime = prefs.getString('appointment_time') ?? '';
    });
  }

  List<String> get _currentDates => List<String>.from(_doctors[_selectedDoctorIndex]['dates']);
  List<String> get _currentTimes => List<String>.from(_doctors[_selectedDoctorIndex]['times']);

  Future<void> _confirmBooking() async {
    if (_selectedTimeIndex == -1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a time slot first.')),
      );
      return;
    }

    final doctorName = _doctors[_selectedDoctorIndex]['name'] as String;
    final dateStr = _currentDates[_selectedDateIndex];
    final timeStr = _currentTimes[_selectedTimeIndex];

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('appointment_is_booked', true);
    await prefs.setString('appointment_doctor', doctorName);
    await prefs.setString('appointment_date', dateStr);
    await prefs.setString('appointment_time', timeStr);

    setState(() {
      _isBooked = true;
      _bookedDoctor = doctorName;
      _bookedDate = dateStr;
      _bookedTime = timeStr;
    });

    if (mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Icon(Icons.check_circle, color: Colors.green, size: 64),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Booking Confirmed!', style: Theme.of(context).textTheme.headlineMedium, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              Text(
                'Your appointment with $doctorName is set for $dateStr at $timeStr.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _cancelAppointment() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('appointment_is_booked', false);
    await prefs.remove('appointment_doctor');
    await prefs.remove('appointment_date');
    await prefs.remove('appointment_time');

    setState(() {
      _isBooked = false;
      _bookedDoctor = '';
      _bookedDate = '';
      _bookedTime = '';
      _selectedTimeIndex = -1;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Appointment cancelled.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveLayout.isDesktop(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dentist Appointments'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isDesktop ? 32.0 : 20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isBooked) ...[
              ResponsiveCard(
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    const Icon(Icons.event_available_rounded, color: Colors.green, size: 64),
                    const SizedBox(height: 16),
                    Text('Upcoming Appointment Confirmed', style: theme.textTheme.headlineMedium?.copyWith(color: Colors.green, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text('$_bookedDate at $_bookedTime', style: theme.textTheme.displaySmall),
                    Text('with $_bookedDoctor', style: theme.textTheme.titleMedium?.copyWith(color: Colors.grey)),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: _cancelAppointment,
                      icon: const Icon(Icons.cancel_outlined),
                      label: const Text('Cancel / Reschedule Appointment'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
            ] else ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: isDesktop ? 5 : 12,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Select Clinical Dentist', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 16),
                        ...List.generate(_doctors.length, (index) {
                          final doc = _doctors[index];
                          final isSelected = _selectedDoctorIndex == index;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: ResponsiveCard(
                              onTap: () => setState(() {
                                _selectedDoctorIndex = index;
                                _selectedDateIndex = 0;
                                _selectedTimeIndex = -1;
                              }),
                              border: Border.all(
                                color: isSelected ? theme.colorScheme.primary : theme.dividerColor.withValues(alpha: 0.1),
                                width: isSelected ? 2 : 1,
                              ),
                              color: isSelected ? theme.colorScheme.primary.withValues(alpha: 0.08) : null,
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 28,
                                    backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.15),
                                    child: Icon(Icons.person, color: theme.colorScheme.primary, size: 30),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(doc['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                        const SizedBox(height: 4),
                                        Text(doc['specialty'], style: TextStyle(color: theme.colorScheme.primary, fontSize: 13, fontWeight: FontWeight.w600)),
                                        const SizedBox(height: 4),
                                        Text(doc['location'], style: const TextStyle(color: Colors.grey, fontSize: 12)),
                                      ],
                                    ),
                                  ),
                                  Text(doc['rating'], style: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                  if (isDesktop) const SizedBox(width: 28),
                  if (isDesktop)
                    Expanded(
                      flex: 7,
                      child: ResponsiveCard(
                        padding: const EdgeInsets.all(28),
                        child: _buildBookingSchedulePanel(context, theme),
                      ),
                    ),
                ],
              ),
              if (!isDesktop) ...[
                const SizedBox(height: 28),
                ResponsiveCard(
                  padding: const EdgeInsets.all(24),
                  child: _buildBookingSchedulePanel(context, theme),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBookingSchedulePanel(BuildContext context, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Select Date', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 14),
        SizedBox(
          height: 76,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: _currentDates.length,
            itemBuilder: (context, index) {
              final isSelected = _selectedDateIndex == index;
              return GestureDetector(
                onTap: () => setState(() {
                  _selectedDateIndex = index;
                  _selectedTimeIndex = -1;
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 76,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    color: isSelected ? theme.colorScheme.primary : theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected ? theme.colorScheme.primary : theme.dividerColor.withValues(alpha: 0.15),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _currentDates[index].split(' ')[0],
                        style: TextStyle(color: isSelected ? Colors.white : theme.textTheme.bodyMedium?.color, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _currentDates[index].split(' ')[1],
                        style: TextStyle(color: isSelected ? Colors.white : theme.textTheme.titleLarge?.color, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 24),
        Text('Available Time Slots (${_doctors[_selectedDoctorIndex]['name']})', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: List.generate(_currentTimes.length, (index) {
            final isSelected = _selectedTimeIndex == index;
            return ChoiceChip(
              label: Text(_currentTimes[index]),
              selected: isSelected,
              onSelected: (selected) {
                setState(() {
                  _selectedTimeIndex = selected ? index : -1;
                });
              },
              selectedColor: theme.colorScheme.primary.withValues(alpha: 0.15),
              backgroundColor: theme.colorScheme.surface,
              labelStyle: TextStyle(
                color: isSelected ? theme.colorScheme.primary : theme.textTheme.bodyMedium?.color,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: isSelected ? theme.colorScheme.primary : theme.dividerColor.withValues(alpha: 0.15),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 32),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _confirmBooking,
            icon: const Icon(Icons.check_circle_rounded),
            label: const Text('Confirm Appointment Booking', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
        ),
      ],
    );
  }
}
