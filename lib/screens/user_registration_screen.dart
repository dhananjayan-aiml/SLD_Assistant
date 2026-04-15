import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/assessment_service.dart';
import '../utils/app_theme.dart';
import '../utils/route_transitions.dart';
import 'dashboard/dashboard_screen.dart';
import 'profiles_home_screen.dart';

class UserRegistrationScreen extends StatefulWidget {
  const UserRegistrationScreen({super.key});

  @override
  State<UserRegistrationScreen> createState() => _UserRegistrationScreenState();
}

class _UserRegistrationScreenState extends State<UserRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final List<String> _grades = ['1', '2', '3', '4', '5', '6', '7', '8'];

  String? _selectedGrade;

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedGrade == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please select a grade')));
      return;
    }

    final userId = await AssessmentService().registerUser(
      _nameController.text,
      int.parse(_ageController.text),
      _selectedGrade!,
    );

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      buildStandardRoute(
        DashboardScreen(
          user: {
            'id': userId,
            'name': _nameController.text,
            'age': int.parse(_ageController.text),
            'grade': _selectedGrade!,
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF7FAFF), Color(0xFFF5F7FB), Color(0xFFEFF7F5)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  children: [
                    _Header(
                      onBack: () {
                        Navigator.pushReplacement(
                          context,
                          buildStandardRoute(const ProfilesHomeScreen()),
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Create learner profile',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    fontSize: 26,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Create a profile so screening results stay organized.',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: Colors.grey.shade700),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'Full name',
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                hintText: 'Enter learner name',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              style: Theme.of(context).textTheme.bodyLarge,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter a name';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 24),
                            _buildAgeField(context),
                            const SizedBox(height: 16),
                            _buildGradeField(context),
                            const SizedBox(height: 28),
                            ElevatedButton(
                              onPressed: _submitForm,
                              child: const Text('Save and open'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAgeField(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Age', style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 8),
        TextFormField(
          controller: _ageController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            hintText: 'Age',
            prefixIcon: Icon(Icons.cake_outlined),
          ),
          style: Theme.of(context).textTheme.bodyLarge,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Required';
            }
            final age = int.tryParse(value);
            if (age == null || age < 5 || age > 18) {
              return '5-18';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildGradeField(BuildContext context) {
    final selectedColor = Theme.of(context).colorScheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Grade', style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 8),
        FormField<String>(
          initialValue: _selectedGrade,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Select a grade';
            }
            return null;
          },
          builder: (field) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: field.errorText == null
                          ? Colors.grey.shade300
                          : Theme.of(context).colorScheme.error,
                    ),
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _grades.map((grade) {
                      final isSelected = _selectedGrade == grade;
                      return ChoiceChip(
                        label: Text('Grade $grade'),
                        selected: isSelected,
                        onSelected: (_) {
                          setState(() => _selectedGrade = grade);
                          field.didChange(grade);
                        },
                        selectedColor: selectedColor.withValues(alpha: 0.16),
                        side: BorderSide(
                          color: isSelected
                              ? selectedColor
                              : Colors.grey.shade300,
                        ),
                        labelStyle: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(
                              color: isSelected
                                  ? selectedColor
                                  : AppTheme.darkText,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                      );
                    }).toList(),
                  ),
                ),
                if (field.errorText != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    field.errorText!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final VoidCallback onBack;

  const _Header({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF102A5C), Color(0xFF2F6BFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(32),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.edit_note_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profile setup',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Add a learner',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: onBack,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
            ),
            child: const Text('Back'),
          ),
        ],
      ),
    );
  }
}
