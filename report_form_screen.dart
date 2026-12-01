
import 'package:flutter/material.dart';

import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';

class ReportFormScreen extends StatefulWidget {
  const ReportFormScreen({super.key});

  @override
  State<ReportFormScreen> createState() =>
      _ReportFormScreenState();
}

class _ReportFormScreenState extends State<ReportFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  void _submitReport() {
    FocusScope.of(context).unfocus();

    if (_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Report submitted successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF03383D),
      appBar: AppBar(
        title: const Text('FryCount Report Form'),
        backgroundColor: const Color(0xFF03383D),
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.assignment_outlined,
                        size: 45,
                        color: Color(0xFF087D38),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Submit a FryCount Report',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 24),

                      AppTextField(
                        controller: _titleController,
                        label: 'Report Title *',
                        hint: 'Enter report title',
                        icon: Icons.title,
                        validator: (value) {
                          if (value == null ||
                              value.trim().isEmpty) {
                            return 'This field is required.';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      AppTextField(
                        controller: _locationController,
                        label: 'Pond / Hatchery Location *',
                        hint: 'Enter location',
                        icon: Icons.location_on_outlined,
                        validator: (value) {
                          if (value == null ||
                              value.trim().isEmpty) {
                            return 'This field is required.';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      AppTextField(
                        controller: _descriptionController,
                        label: 'Description *',
                        hint: 'Describe your observation',
                        icon: Icons.description_outlined,
                        maxLines: 4,
                        validator: (value) {
                          if (value == null ||
                              value.trim().isEmpty) {
                            return 'This field is required.';
                          }
                          if (value.trim().length < 10) {
                            return 'Enter at least 10 characters.';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 24),

                      AppButton(
                        label: 'Submit Report',
                        onPressed: _submitReport,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
