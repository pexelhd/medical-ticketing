import 'package:flutter/material.dart';
import '../../utils/colors.dart';
import '../../utils/text_styles.dart';
import '../../widgets/ai_chat_overlay.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.grey100,
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1A2E),
        foregroundColor: AppColors.white,
        title: const Text('Reports & Analytics'),
      ),
      body: AiChatOverlay(
        role: 'admin',
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.bar_chart_outlined,
                  size: 80, color: AppColors.grey400),
              const SizedBox(height: 24),
              Text('Reports & Analytics Coming Soon',
                  style: AppTextStyles.h5
                      .copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 12),
              Text(
                'Patient visit logs, consultation statistics,\n'
                'staff activity reports, and department analytics\n'
                'will appear here.',
                style: AppTextStyles.bodyMedium
                    .copyWith(color: AppColors.textHint),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
