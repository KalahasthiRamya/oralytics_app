import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/user_provider.dart';
import '../widgets/responsive_layout.dart';
import '../widgets/responsive_card.dart';

class DentistAppointmentScreen extends StatefulWidget {
  final SharedPreferences? prefs;
  final String? userIdOverride;
  final DateTime? currentDateOverride;
  final Future<bool> Function(String doctor, String date, String time)? onSaveOverride;
  final Future<bool> Function()? onCancelOverride;

  const DentistAppointmentScreen({
    super.key,
    this.prefs,
    this.userIdOverride,
    this.currentDateOverride,
    this.onSaveOverride,
    this.onCancelOverride,
  });

  static String storageKeyIsBooked(String uid) => 'oralytics_appointment_${uid}_is_booked';
  static String storageKeyDoctor(String uid) => 'oralytics_appointment_${uid}_doctor';
  static String storageKeyDate(String uid) => 'oralytics_appointment_${uid}_date';
  static String storageKeyTime(String uid) => 'oralytics_appointment_${uid}_time';

  static const List<String> weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static String formatDateForSchedule(DateTime date) {
    final weekday = weekdayNames[date.weekday - 1];
    final dayStr = date.day.toString().padLeft(2, '0');
    return '$weekday $dayStr';
  }

  static Future<bool> saveAppointment(
    SharedPreferences prefs,
    String uid, {
    required String doctor,
    required String date,
    required String time,
  }) async {
    try {
      final s1 = await prefs.setBool(storageKeyIsBooked(uid), true);
      final s2 = await prefs.setString(storageKeyDoctor(uid), doctor);
      final s3 = await prefs.setString(storageKeyDate(uid), date);
      final s4 = await prefs.setString(storageKeyTime(uid), time);
      return s1 && s2 && s3 && s4;
    } catch (e) {
      debugPrint('Error saving appointment: $e');
      return false;
    }
  }

  static Future<bool> cancelAppointmentData(
    SharedPreferences prefs,
    String uid,
  ) async {
    try {
      final s1 = await prefs.setBool(storageKeyIsBooked(uid), false);
      final s2 = await prefs.remove(storageKeyDoctor(uid));
      final s3 = await prefs.remove(storageKeyDate(uid));
      final s4 = await prefs.remove(storageKeyTime(uid));
      return s1 && s2 && s3 && s4;
    } catch (e) {
      debugPrint('Error cancelling appointment: $e');
      return false;
    }
  }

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
      'times': ['08:30 AM', '10:00 AM', '01:30 PM', '03:00 PM'],
    },
    {
      'name': 'Dr. Michael Chen',
      'specialty': 'Orthodontist & Aligner Specialist',
      'rating': '4.8 ★',
      'location': 'Dental Wellness Center, Bay 12',
      'times': ['09:15 AM', '11:30 AM', '02:00 PM', '04:30 PM', '05:15 PM'],
    },
    {
      'name': 'Dr. Emily Stone',
      'specialty': 'Periodontist & Gum Specialist',
      'rating': '4.9 ★',
      'location': 'Clinical Periodontics Wing, Floor 2',
      'times': ['10:00 AM', '12:00 PM', '03:30 PM', '05:00 PM'],
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadSavedAppointment();
  }

  String? _resolveUserId(SharedPreferences prefs) {
    if (widget.userIdOverride != null) {
      final overrideId = widget.userIdOverride!.trim();
      return overrideId.isNotEmpty ? overrideId : null;
    }

    try {
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      if (userProvider.isLoggedIn && userProvider.uid.trim().isNotEmpty) {
        return userProvider.uid.trim();
      }
      return null;
    } catch (_) {
      // Provider not found in widget tree; check SharedPreferences directly
    }

    final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
    final uid = prefs.getString('user_uid');
    if (isLoggedIn && uid != null && uid.trim().isNotEmpty) {
      return uid.trim();
    }

    return null;
  }

  Future<void> _loadSavedAppointment() async {
    final prefs = widget.prefs ?? await SharedPreferences.getInstance();
    final uid = _resolveUserId(prefs);
    if (uid == null) {
      if (mounted) {
        setState(() {
          _isBooked = false;
          _bookedDoctor = '';
          _bookedDate = '';
          _bookedTime = '';
        });
      }
      return;
    }

    final isBooked = prefs.getBool(DentistAppointmentScreen.storageKeyIsBooked(uid)) ?? false;
    final doctor = prefs.getString(DentistAppointmentScreen.storageKeyDoctor(uid)) ?? '';
    final date = prefs.getString(DentistAppointmentScreen.storageKeyDate(uid)) ?? '';
    final time = prefs.getString(DentistAppointmentScreen.storageKeyTime(uid)) ?? '';

    if (mounted) {
      setState(() {
        _isBooked = isBooked;
        _bookedDoctor = doctor;
        _bookedDate = date;
        _bookedTime = time;
      });
    }
  }

  List<String> _getDatesForDoctor(int doctorIndex) {
    final base = widget.currentDateOverride ?? DateTime.now();
    const doctorOffsets = [
      [1, 2, 3, 4],
      [2, 4, 5, 6],
      [3, 5, 6, 7],
    ];
    final offsets = doctorIndex >= 0 && doctorIndex < doctorOffsets.length
        ? doctorOffsets[doctorIndex]
        : [1, 2, 3, 4];

    return offsets.map((offset) {
      final date = base.add(Duration(days: offset));
      return DentistAppointmentScreen.formatDateForSchedule(date);
    }).toList();
  }

  List<String> get _currentDates => _getDatesForDoctor(_selectedDoctorIndex);
  List<String> get _currentTimes => List<String>.from(_doctors[_selectedDoctorIndex]['times']);

  Future<void> _confirmBooking() async {
    if (_selectedTimeIndex == -1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a time slot first.')),
      );
      return;
    }

    final prefs = widget.prefs ?? await SharedPreferences.getInstance();
    final uid = _resolveUserId(prefs);
    if (uid == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to save appointment for current session. Please sign in with a verified account.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    final doctorName = _doctors[_selectedDoctorIndex]['name'] as String;
    final dateStr = _currentDates[_selectedDateIndex];
    final timeStr = _currentTimes[_selectedTimeIndex];

    bool saveSuccess = false;
    if (widget.onSaveOverride != null) {
      saveSuccess = await widget.onSaveOverride!(doctorName, dateStr, timeStr);
    } else {
      saveSuccess = await DentistAppointmentScreen.saveAppointment(
        prefs,
        uid,
        doctor: doctorName,
        date: dateStr,
        time: timeStr,
      );
    }

    if (!mounted) return;

    if (!saveSuccess) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to save demonstration appointment. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isBooked = true;
      _bookedDoctor = doctorName;
      _bookedDate = dateStr;
      _bookedTime = timeStr;
    });

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Icon(Icons.check_circle_outline, color: Colors.green, size: 64),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Demonstration Booking Saved',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Text(
              'Your demonstration booking with $doctorName is set for $dateStr at $timeStr.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Text(
              'Note: This is a demonstration booking saved locally. No real clinic appointment has been made.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontStyle: FontStyle.italic),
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

  Future<void> _cancelAppointment() async {
    final prefs = widget.prefs ?? await SharedPreferences.getInstance();
    final uid = _resolveUserId(prefs);
    if (uid == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to cancel appointment: unverified user session.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    bool cancelSuccess = false;
    if (widget.onCancelOverride != null) {
      cancelSuccess = await widget.onCancelOverride!();
    } else {
      cancelSuccess = await DentistAppointmentScreen.cancelAppointmentData(prefs, uid);
    }

    if (!mounted) return;

    if (!cancelSuccess) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to cancel demonstration appointment. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isBooked = false;
      _bookedDoctor = '';
      _bookedDate = '';
      _bookedTime = '';
      _selectedTimeIndex = -1;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Demonstration appointment cancelled.')),
    );
  }

  Widget _buildSafetyNotice(ThemeData theme) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.amber.shade900.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.amber.shade700, width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, color: Colors.amber.shade800, size: 28),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PROTOTYPE / DEMONSTRATION MODE',
                  style: TextStyle(
                    color: Colors.amber.shade900,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'PROTOTYPE / DEMONSTRATION MODE: This workflow does not schedule a real dental appointment. Contact a licensed dental clinic directly for clinical care.',
                  style: TextStyle(
                    color: theme.textTheme.bodyMedium?.color ?? Colors.black87,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'All dentists, clinic details, ratings, and time slots shown below are illustrative demonstration data and not verified real-world booking options.',
                  style: TextStyle(
                    color: theme.textTheme.bodySmall?.color ?? Colors.black54,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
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
            _buildSafetyNotice(theme),
            if (_isBooked) ...[
              ResponsiveCard(
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    const Icon(Icons.bookmark_added_rounded, color: Colors.green, size: 64),
                    const SizedBox(height: 16),
                    Text('Demonstration Appointment Saved', style: theme.textTheme.headlineMedium?.copyWith(color: Colors.green, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text('Saved locally on device (Demonstration mode)', style: theme.textTheme.bodyMedium?.copyWith(color: Colors.grey, fontStyle: FontStyle.italic)),
                    const SizedBox(height: 12),
                    Text('$_bookedDate at $_bookedTime', style: theme.textTheme.displaySmall),
                    Text('with $_bookedDoctor', style: theme.textTheme.titleMedium?.copyWith(color: Colors.grey)),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: _cancelAppointment,
                      icon: const Icon(Icons.cancel_outlined),
                      label: const Text('Cancel Demonstration Appointment'),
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
                        Text('Select Dentist (Demonstration)', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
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
        Text('Demonstration Time Slots (${_doctors[_selectedDoctorIndex]['name']})', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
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
            icon: const Icon(Icons.bookmark_add_rounded),
            label: const Text('Save Demonstration Booking', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
        ),
      ],
    );
  }
}
