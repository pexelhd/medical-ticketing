import 'package:flutter/material.dart';
import '../../utils/colors.dart';
import '../../utils/text_styles.dart';
import '../../widgets/ai_chat_overlay.dart';

class SystemConfigScreen extends StatelessWidget {
  const SystemConfigScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.grey100,
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1A2E),
        foregroundColor: AppColors.white,
        title: const Text('System Configuration'),
      ),
      body: AiChatOverlay(
        role: 'admin',
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.settings_outlined,
                  size: 80, color: AppColors.grey400),
              const SizedBox(height: 24),
              Text('System Configuration Coming Soon',
                  style: AppTextStyles.h5
                      .copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 12),
              Text(
                'Clinic schedules, doctor availability,\n'
                'department management, and queue rules\n'
                'will be configurable here.',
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
