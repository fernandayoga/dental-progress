class Validators {
  static final RegExp _nameRegex = RegExp(r"^[a-zA-Z\s.'-]+$");
  static final RegExp _hasLetterRegex = RegExp(r'[a-zA-Z]');
  static final RegExp _phoneAllowedRegex = RegExp(r'^\+?[0-9\s-]+$');

  static String? required(String? value, [String fieldName = 'This field']) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }

  static String? patientName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Patient name is required';
    }
    final trimmed = value.trim();
    if (trimmed.length < 2) {
      return 'Patient name must be at least 2 characters';
    }
    if (trimmed.length > 100) {
      return 'Patient name cannot exceed 100 characters';
    }
    if (!_nameRegex.hasMatch(trimmed) || !_hasLetterRegex.hasMatch(trimmed)) {
      return 'Full name can only contain letters (no numbers or symbols)';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email address is required';
    }
    final emailRegex = RegExp(r'^\S+@\S+\.\S+$');
    if (!emailRegex.hasMatch(value.trim())) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 6) {
      return 'Password must be at least 6 characters';
    }
    return null;
  }

  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Phone number is required';
    }
    final trimmed = value.trim();
    if (!_phoneAllowedRegex.hasMatch(trimmed)) {
      return 'Phone number can only contain digits (0-9)';
    }
    final digitsOnly = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.length < 10 || digitsOnly.length > 15) {
      return 'Phone number must be between 10 and 15 digits';
    }
    return null;
  }

  static String? note(String? value) {
    if (value != null && value.length > 1000) {
      return 'Note cannot exceed 1000 characters';
    }
    return null;
  }
}
