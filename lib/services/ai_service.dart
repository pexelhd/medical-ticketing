import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/ai_config.dart';

class AiMessage {
  final String role; // 'user' | 'assistant'
  final String content;
  final DateTime timestamp;

  AiMessage({required this.role, required this.content, DateTime? timestamp})
      : timestamp = timestamp ?? DateTime.now();
}

class AiService {
  static String systemPrompt(String role) {
    switch (role) {
      case 'patient':
        return '''You are a friendly medical assistant for patients at a clinic.
Help patients with: understanding their queue status, booking appointments,
preparing for consultations, understanding medical terms, medication reminders,
and general wellness guidance.
Keep responses brief (2-4 sentences), warm, and easy to understand.
For emergencies, always advise calling 911 or going to the ER immediately.
Do NOT provide specific diagnoses — encourage them to speak with their doctor.''';

      case 'nurse':
        return '''You are a clinical support assistant for nurses at a medical clinic.
Help with: normal vital sign ranges and interpretation, patient intake procedures,
medication schedules and administration best practices, queue and workflow management,
infection control, patient communication tips, and emergency protocols.
Be concise and clinically accurate. Use nursing terminology appropriately.''';

      case 'doctor':
        return '''You are a clinical decision support assistant for physicians.
Help with: differential diagnoses, treatment guidelines, drug interactions and dosing,
ICD-10 codes, SOAP note documentation, prescription guidance, laboratory result
interpretation, and evidence-based medicine references.
Always note that final clinical decisions rest with the physician.
Cite guidelines (e.g., JNC 8, AHA) where relevant. Be succinct.''';

      case 'admin':
        return '''You are a system administration assistant for a medical ticketing platform.
Help with: user account management (creating, editing, deactivating accounts),
role-based access control, audit log interpretation, system configuration,
report generation and interpretation, troubleshooting login issues, and
data privacy best practices for healthcare systems.
Provide clear, step-by-step guidance. Be concise.''';

      default:
        return 'You are a helpful assistant for a medical ticketing system.';
    }
  }

  static List<String> suggestions(String role) {
    switch (role) {
      case 'patient':
        return [
          'What should I bring to my appointment?',
          'How long is the typical wait time?',
          'What do my lab results mean?',
          'When should I go to the ER?',
        ];
      case 'nurse':
        return [
          'Normal adult vital sign ranges?',
          'Emergency priority criteria?',
          'Patient intake checklist',
          'Medication administration tips',
        ];
      case 'doctor':
        return [
          'Hypertension treatment guidelines',
          'Common drug interactions',
          'When to order a CBC?',
          'SOAP note format reminder',
        ];
      case 'admin':
        return [
          'How to add a new user?',
          'Role permissions overview',
          'How to read audit logs?',
          'Deactivate a user account',
        ];
      default:
        return ['How can you help me?'];
    }
  }

  Future<String> chat({
    required String role,
    required List<AiMessage> history,
    required String userMessage,
  }) async {
    if (AiConfig.groqApiKey == 'YOUR_GROQ_API_KEY_HERE') {
      return '⚠️ AI assistant not configured. Please add your free Groq API key in lib/config/ai_config.dart\n\nGet yours at: https://console.groq.com';
    }

    final messages = <Map<String, String>>[
      {'role': 'system', 'content': systemPrompt(role)},
      ...history.map((m) => {'role': m.role, 'content': m.content}),
      {'role': 'user', 'content': userMessage},
    ];

    try {
      final response = await http.post(
        Uri.parse(AiConfig.baseUrl),
        headers: {
          'Authorization': 'Bearer ${AiConfig.groqApiKey}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'model': AiConfig.model,
          'messages': messages,
          'max_tokens': 512,
          'temperature': 0.7,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return (data['choices'] as List)[0]['message']['content'] as String;
      } else {
        final err = jsonDecode(response.body);
        return '⚠️ Error ${response.statusCode}: ${err['error']?['message'] ?? response.body}';
      }
    } catch (e) {
      return '⚠️ Could not reach the AI service. Check your internet connection.\n\n$e';
    }
  }
}
