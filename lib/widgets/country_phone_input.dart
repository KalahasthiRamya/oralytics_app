import 'package:flutter/material.dart';

class Country {
  final String name;
  final String code;
  final String dialCode;
  final String flag;

  const Country({
    required this.name,
    required this.code,
    required this.dialCode,
    required this.flag,
  });
}

class CountryPhoneInput extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String labelText;
  final String? Function(String?)? validator;
  final ValueChanged<Country>? onCountryChanged;

  const CountryPhoneInput({
    super.key,
    required this.controller,
    this.focusNode,
    this.labelText = 'Phone Number',
    this.validator,
    this.onCountryChanged,
  });

  static final RegExp _e164Regex = RegExp(r'^\+[1-9]\d{7,14}$');
  static final RegExp _indiaE164Regex = RegExp(r'^\+91[1-9]\d{9}$');

  /// Normalizes a raw phone number into E.164 format using [dialCode].
  /// Returns an empty string if empty or containing unsupported characters.
  static String normalizeToE164(String rawInput, {String dialCode = '+91'}) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return '';

    if (RegExp(r'[^0-9+\s\-().]').hasMatch(trimmed)) {
      return '';
    }

    final compact = trimmed.replaceAll(RegExp(r'[\s\-().]'), '');
    if (compact.isEmpty) return '';

    final dialDigits = dialCode.replaceAll(RegExp(r'\D'), '');

    if (compact.startsWith('+')) {
      var afterPlus = compact.substring(1).replaceAll('+', '');
      if (afterPlus.isEmpty || !RegExp(r'^\d+$').hasMatch(afterPlus)) {
        return '';
      }
      if (dialDigits.isNotEmpty && afterPlus.startsWith('$dialDigits$dialDigits')) {
        final collapsed = afterPlus.substring(dialDigits.length);
        if (collapsed.length >= dialDigits.length + 7) {
          afterPlus = collapsed;
        }
      }
      if (dialDigits.isNotEmpty &&
          afterPlus.startsWith('${dialDigits}0') &&
          afterPlus.length > dialDigits.length + 1) {
        final subscriber = afterPlus.substring(dialDigits.length).replaceFirst(RegExp(r'^0+'), '');
        afterPlus = '$dialDigits$subscriber';
      }
      return '+$afterPlus';
    }

    if (!RegExp(r'^\d+$').hasMatch(compact)) {
      return '';
    }

    final national = compact.replaceFirst(RegExp(r'^0+'), '');
    if (national.isEmpty) return '';

    if (dialDigits == '91' && national.startsWith('91') && national.length == 12) {
      return '+$national';
    }
    if (dialDigits == '1' && national.startsWith('1') && national.length == 11) {
      return '+$national';
    }
    if (dialDigits.length >= 2 &&
        dialDigits != '91' &&
        dialDigits != '1' &&
        national.startsWith(dialDigits) &&
        national.length >= dialDigits.length + 7 &&
        national.length <= 15) {
      return '+$national';
    }

    if (dialDigits.isEmpty) return '+$national';
    return '+$dialDigits$national';
  }

  /// Validates that [phone] conforms to strict E.164 international format.
  static bool isValidE164(String phone) {
    if (!_e164Regex.hasMatch(phone)) return false;
    if (phone.startsWith('+91')) {
      return _indiaE164Regex.hasMatch(phone);
    }
    return true;
  }

  /// Validates [rawInput] after E.164 normalization with [dialCode].
  static String? validatePhoneNumber(String? rawInput, {String dialCode = '+91'}) {
    final value = rawInput?.trim() ?? '';
    if (value.isEmpty) {
      return 'Please enter your phone number';
    }
    final normalized = normalizeToE164(value, dialCode: dialCode);
    if (!isValidE164(normalized)) {
      if (normalized.startsWith('+91') || (dialCode == '+91' && !value.startsWith('+'))) {
        return 'Enter a valid 10-digit mobile number (with $dialCode) or E.164 format';
      }
      return 'Enter a valid phone number in international format (e.g. +919876543210)';
    }
    return null;
  }

  static const List<Country> countries = [
    Country(name: 'India', code: 'IN', dialCode: '+91', flag: '🇮🇳'),
    Country(name: 'United States', code: 'US', dialCode: '+1', flag: '🇺🇸'),
    Country(name: 'United Kingdom', code: 'GB', dialCode: '+44', flag: '🇬🇧'),
    Country(name: 'Canada', code: 'CA', dialCode: '+1', flag: '🇨🇦'),
    Country(name: 'Australia', code: 'AU', dialCode: '+61', flag: '🇦🇺'),
    Country(name: 'Germany', code: 'DE', dialCode: '+49', flag: '🇩🇪'),
    Country(name: 'France', code: 'FR', dialCode: '+33', flag: '🇫🇷'),
    Country(name: 'Japan', code: 'JP', dialCode: '+81', flag: '🇯🇵'),
    Country(name: 'United Arab Emirates', code: 'AE', dialCode: '+971', flag: '🇦🇪'),
    Country(name: 'Singapore', code: 'SG', dialCode: '+65', flag: '🇸🇬'),
    Country(name: 'Brazil', code: 'BR', dialCode: '+55', flag: '🇧🇷'),
    Country(name: 'Malaysia', code: 'MY', dialCode: '+60', flag: '🇲🇾'),
    Country(name: 'Nigeria', code: 'NG', dialCode: '+234', flag: '🇳🇬'),
    Country(name: 'South Africa', code: 'ZA', dialCode: '+27', flag: '🇿🇦'),
    Country(name: 'Mexico', code: 'MX', dialCode: '+52', flag: '🇲🇽'),
  ];

  static Country getCountryFromPhone(String phone) {
    final trimmed = phone.trim();
    if (trimmed.isEmpty) return countries.first;
    for (final country in countries) {
      if (trimmed.startsWith(country.dialCode)) {
        return country;
      }
    }
    return countries.first;
  }

  @override
  State<CountryPhoneInput> createState() => _CountryPhoneInputState();
}

class _CountryPhoneInputState extends State<CountryPhoneInput> {
  late Country _selectedCountry;

  @override
  void initState() {
    super.initState();
    _selectedCountry = CountryPhoneInput.getCountryFromPhone(widget.controller.text);
  }

  void _showCountryPicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Select Country Code',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.separated(
                  itemCount: CountryPhoneInput.countries.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final country = CountryPhoneInput.countries[index];
                    return ListTile(
                      leading: Text(country.flag, style: const TextStyle(fontSize: 24)),
                      title: Text(country.name),
                      trailing: Text(
                        country.dialCode,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      onTap: () {
                        setState(() {
                          _selectedCountry = country;
                        });
                        widget.onCountryChanged?.call(country);
                        Navigator.of(context).pop();
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return TextFormField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      keyboardType: TextInputType.phone,
      validator: widget.validator,
      decoration: InputDecoration(
        labelText: widget.labelText,
        prefixIcon: InkWell(
          onTap: _showCountryPicker,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_selectedCountry.flag, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 6),
                Text(
                  _selectedCountry.dialCode,
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const Icon(Icons.arrow_drop_down, size: 20),
                const SizedBox(width: 4),
                Container(
                  height: 24,
                  width: 1,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                ),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
