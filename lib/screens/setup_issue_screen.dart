import 'package:flutter/material.dart';

class SetupIssueScreen extends StatelessWidget {
  const SetupIssueScreen({super.key, required this.errorMessage});

  final String errorMessage;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Setup Required')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Supabase initialization failed.',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            const Text(
              'Run the app with SUPABASE_URL and SUPABASE_ANON_KEY dart-defines, and ensure the topics table exists.',
            ),
            const SizedBox(height: 12),
            Text(
              errorMessage,
              style: const TextStyle(color: Colors.redAccent),
            ),
          ],
        ),
      ),
    );
  }
}
