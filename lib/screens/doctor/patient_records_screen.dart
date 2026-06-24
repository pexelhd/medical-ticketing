import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../models/consultation_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../utils/colors.dart';
import '../../widgets/ai_chat_overlay.dart';
import '../../utils/text_styles.dart';
import '../../widgets/custom_text_field.dart';

class PatientRecordsScreen extends StatefulWidget {
  const PatientRecordsScreen({super.key});

  @override
  State<PatientRecordsScreen> createState() => _PatientRecordsScreenState();
}

class _PatientRecordsScreenState extends State<PatientRecordsScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final AuthService _authService = AuthService();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  UserModel? _selectedPatient;
  UserModel? _currentUser;

  @override
  void initState() {
    super.initState();
    _authService.getCurrentUserData().then((user) {
      if (mounted && user != null) setState(() => _currentUser = user);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.grey100,
      appBar: AppBar(
        backgroundColor: AppColors.cardBlue,
        foregroundColor: AppColors.white,
        title: const Text('Patient Records'),
      ),
      body: AiChatOverlay(
        role: 'doctor',
        child: Row(
          children: [
            Container(
              width: 350,
            color: AppColors.white,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  child: CustomTextField(
                    hintText: 'Search patients...',
                    controller: _searchController,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    backgroundColor: AppColors.grey100,
                    textColor: AppColors.textPrimary,
                  ),
                ),
                Expanded(
                  child: StreamBuilder<List<UserModel>>(
                    stream: _firestoreService.getUsersByRole('patient'),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                            child: CircularProgressIndicator(
                                color: AppColors.primary));
                      }
                      final patients = (snapshot.data ?? [])
                          .where((p) =>
                              _searchQuery.isEmpty ||
                              p.fullName
                                  .toLowerCase()
                                  .contains(_searchQuery.toLowerCase()))
                          .toList();
                      if (patients.isEmpty) {
                        return Center(
                            child: Text('No patients found',
                                style: AppTextStyles.bodyMedium
                                    .copyWith(color: AppColors.textSecondary)));
                      }
                      return ListView.builder(
                        itemCount: patients.length,
                        itemBuilder: (context, index) {
                          final patient = patients[index];
                          final isSelected = _selectedPatient?.id == patient.id;
                          return _buildPatientListItem(patient, isSelected);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
              child: _selectedPatient != null
                  ? _buildPatientDetails()
                  : _buildEmptyState()),
          ],
        ),
      ),
    );
  }

  Widget _buildPatientListItem(UserModel patient, bool isSelected) {
    return InkWell(
      onTap: () => setState(() => _selectedPatient = patient),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.cardBlue.withValues(alpha: 0.1) : null,
          border: Border(
              left: BorderSide(
                  color: isSelected ? AppColors.cardBlue : Colors.transparent,
                  width: 3),
              bottom: BorderSide(color: AppColors.grey200)),
        ),
        child: Row(
          children: [
            CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                child: Text(
                    patient.fullName.isNotEmpty ? patient.fullName[0] : '?',
                    style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.bold))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(patient.fullName,
                      style: AppTextStyles.bodyMedium
                          .copyWith(fontWeight: FontWeight.w600)),
                  Text('${patient.gender ?? 'N/A'} • ${patient.phone.isNotEmpty ? patient.phone : 'N/A'}',
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textSecondary)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right,
                color: AppColors.textSecondary, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.person_search, size: 64, color: AppColors.grey400),
          const SizedBox(height: 16),
          Text('Search for a patient',
              style: AppTextStyles.bodyLarge
                  .copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          Text('Select a patient from the list to view their records',
              style:
                  AppTextStyles.bodySmall.copyWith(color: AppColors.textHint)),
        ],
      ),
    );
  }

  Widget _buildPatientDetails() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                CircleAvatar(
                    radius: 36,
                    backgroundColor: AppColors.cardBlue.withValues(alpha: 0.1),
                    child: Text(
                        _selectedPatient!.fullName.isNotEmpty
                            ? _selectedPatient!.fullName[0]
                            : '?',
                        style: AppTextStyles.h3
                            .copyWith(color: AppColors.cardBlue))),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_selectedPatient!.fullName, style: AppTextStyles.h5),
                      const SizedBox(height: 4),
                      Text(
                          '${_selectedPatient!.gender ?? 'N/A'} • ${_selectedPatient!.phone}',
                          style: AppTextStyles.bodySmall
                              .copyWith(color: AppColors.textSecondary)),
                      const SizedBox(height: 8),
                      Row(children: [
                        _buildInfoChip(
                            'Patient ID', _selectedPatient!.id.substring(0, 8)),
                        const SizedBox(width: 8),
                        _buildInfoChip(
                            'Blood Type', _selectedPatient!.bloodType ?? 'N/A'),
                      ]),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _scheduleFollowUp(),
                  icon: const Icon(Icons.event),
                  label: const Text('Schedule Follow-up'),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.cardBlue),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                  child: _buildMedicalInfoCard('Allergies',
                      _selectedPatient!.allergies ?? [], AppColors.cardRed)),
              const SizedBox(width: 16),
              Expanded(
                  child: _buildMedicalInfoCard(
                      'Conditions',
                      _selectedPatient!.medicalConditions ?? [],
                      AppColors.cardOrange)),
            ],
          ),
          const SizedBox(height: 24),
          Text('Consultation History', style: AppTextStyles.h6),
          const SizedBox(height: 16),
          StreamBuilder<List<ConsultationModel>>(
            stream:
                _firestoreService.getPatientConsultations(_selectedPatient!.id),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary));
              }
              final consultations = snapshot.data ?? [];
              if (consultations.isEmpty) {
                return Text('No consultations found',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary));
              }
              return Column(
                  children: consultations
                      .map((c) => _buildConsultationCard(c))
                      .toList());
            },
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: AppColors.grey100, borderRadius: BorderRadius.circular(16)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('$label: ',
            style:
                AppTextStyles.caption.copyWith(color: AppColors.textSecondary)),
        Text(value,
            style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600)),
      ]),
    );
  }

  Widget _buildMedicalInfoCard(String title, List<String> items, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: AppColors.white, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6)),
                child: Icon(Icons.info_outline, color: color, size: 16)),
            const SizedBox(width: 8),
            Text(title,
                style: AppTextStyles.bodySmall
                    .copyWith(fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 12),
          if (items.isEmpty)
            Text('None recorded',
                style:
                    AppTextStyles.caption.copyWith(color: AppColors.textHint))
          else
            ...items.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(children: [
                    Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                            color: color, shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Text(item, style: AppTextStyles.bodySmall),
                  ]),
                )),
        ],
      ),
    );
  }

  Widget _buildConsultationCard(ConsultationModel c) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: AppColors.white, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: AppColors.cardBlue.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.medical_services,
                    color: AppColors.cardBlue)),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(c.diagnosis ?? 'Consultation',
                      style: AppTextStyles.bodyMedium
                          .copyWith(fontWeight: FontWeight.w600)),
                  Text(c.doctorName,
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.cardBlue)),
                ])),
            Text(
                '${c.consultationDate.month}/${c.consultationDate.day}/${c.consultationDate.year}',
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textSecondary)),
          ]),
          const Divider(height: 24),
          Text('Notes: ${c.notes ?? 'No notes'}',
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  void _scheduleFollowUp() async {
    if (_selectedPatient == null || _currentUser == null) return;
    DateTime? selectedDate;
    String? selectedTime;
    final reasonController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Schedule Follow-up'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: DateTime.now().add(const Duration(days: 7)),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) {
                    setDialogState(() => selectedDate = picked);
                  }
                },
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Recommended Date',
                    labelStyle: const TextStyle(color: AppColors.textSecondary),
                    prefixIcon: const Icon(Icons.calendar_today,
                        color: AppColors.textSecondary),
                    filled: true,
                    fillColor: AppColors.grey100,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none),
                  ),
                  child: Text(
                    selectedDate == null
                        ? 'Tap to select date'
                        : '${selectedDate!.month}/${selectedDate!.day}/${selectedDate!.year}',
                    style: TextStyle(
                      color: selectedDate == null
                          ? AppColors.textHint
                          : AppColors.textPrimary,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                  initialValue: selectedTime,
                  dropdownColor: AppColors.white,
                  style: const TextStyle(
                      color: AppColors.textPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    labelText: 'Time Slot',
                    labelStyle: const TextStyle(color: AppColors.textSecondary),
                    prefixIcon: const Icon(Icons.access_time,
                        color: AppColors.textSecondary),
                    filled: true,
                    fillColor: AppColors.grey100,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none),
                  ),
                  items: ['9:00 AM', '10:00 AM', '11:00 AM', '2:00 PM', '3:00 PM', '4:00 PM']
                      .map((e) => DropdownMenuItem(
                          value: e,
                          child: Text(e,
                              style: const TextStyle(
                                  color: AppColors.textPrimary))))
                      .toList(),
                  onChanged: (v) => setDialogState(() => selectedTime = v)),
              const SizedBox(height: 12),
              TextField(
                  controller: reasonController,
                  style: const TextStyle(
                      color: AppColors.textPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    labelText: 'Reason for Follow-up',
                    labelStyle: const TextStyle(color: AppColors.textSecondary),
                    hintText: 'e.g., Monitor blood pressure',
                    hintStyle: const TextStyle(color: AppColors.textHint),
                    filled: true,
                    fillColor: AppColors.grey100,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none),
                  ),
                  maxLines: 2),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            ElevatedButton(
                onPressed: selectedDate == null || selectedTime == null
                    ? null
                    : () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.cardBlue),
                child: const Text('Schedule')),
          ],
        ),
      ),
    );

    final reason = reasonController.text.trim();
    reasonController.dispose();

    if (confirmed != true || selectedDate == null || selectedTime == null) {
      return;
    }

    try {
      await _firestoreService.createAppointment(
        patientId: _selectedPatient!.id,
        patientName: _selectedPatient!.fullName,
        doctorId: _currentUser!.id,
        doctorName: _currentUser!.fullName,
        appointmentDate: selectedDate!,
        timeSlot: selectedTime!,
        reason: reason.isEmpty ? null : reason,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Follow-up scheduled')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to schedule: $e')));
      }
    }
  }
}
