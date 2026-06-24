import 'package:flutter/material.dart';
import '../../models/consultation_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../utils/colors.dart';
import '../../widgets/ai_chat_overlay.dart';
import '../../utils/text_styles.dart';

class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key});

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final FirestoreService _firestoreService = FirestoreService();
  final AuthService _authService = AuthService();
  UserModel? _currentUser;
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  Future<void> _loadData() async {
    final user = await _authService.getCurrentUserData();
    if (mounted) {
      setState(() {
        _currentUser = user;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.grey100,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        title: Text('Medical Records',
            style: AppTextStyles.h5.copyWith(color: AppColors.textPrimary)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(100),
          child: Column(
            children: [
              // Search Bar — now actually filters both tabs
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: TextField(
                  onChanged: (value) =>
                      setState(() => _searchQuery = value.trim().toLowerCase()),
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Search records...',
                    hintStyle: AppTextStyles.bodyMedium
                        .copyWith(color: AppColors.textHint),
                    prefixIcon: const Icon(Icons.search,
                        color: AppColors.textSecondary),
                    filled: true,
                    fillColor: AppColors.grey100,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  ),
                ),
              ),
              TabBar(
                controller: _tabController,
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: AppColors.primary,
                isScrollable: true,
                tabs: const [
                  Tab(text: 'Consultations'),
                  Tab(text: 'Prescriptions'),
                ],
              ),
            ],
          ),
        ),
      ),
      body: AiChatOverlay(
        role: 'patient',
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary))
            : _currentUser == null
                ? const Center(child: Text('Please log in to view records'))
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildConsultationsTab(),
                      _buildPrescriptionsTab(),
                    ],
                  ),
      ),
    );
  }

  Widget _buildConsultationsTab() {
    return StreamBuilder<List<ConsultationModel>>(
      stream: _firestoreService.getPatientConsultations(_currentUser!.id),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: AppColors.primary));
        }

        var consultations = snapshot.data ?? [];

        if (_searchQuery.isNotEmpty) {
          consultations = consultations.where((c) {
            final haystack = [
              c.diagnosis ?? '',
              c.doctorName,
              c.chiefComplaint ?? '',
            ].join(' ').toLowerCase();
            return haystack.contains(_searchQuery);
          }).toList();
        }

        if (consultations.isEmpty) {
          return _buildEmptyState(
            icon: Icons.medical_services_outlined,
            title: _searchQuery.isNotEmpty
                ? 'No matching consultations'
                : 'No consultation records yet',
            subtitle: _searchQuery.isNotEmpty
                ? 'Try a different search term'
                : 'Your consultation history will appear here after your first visit',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(24),
          itemCount: consultations.length,
          itemBuilder: (context, index) {
            return _buildConsultationCard(consultations[index]);
          },
        );
      },
    );
  }

  Widget _buildConsultationCard(ConsultationModel consultation) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)
        ],
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.all(16),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.medical_services, color: AppColors.primary),
        ),
        title: Text(consultation.diagnosis ?? 'Consultation',
            style:
                AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(consultation.doctorName,
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textSecondary)),
            Text(_formatDate(consultation.consultationDate),
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textSecondary)),
          ],
        ),
        children: [
          const Divider(),
          const SizedBox(height: 8),
          if (consultation.chiefComplaint != null)
            _buildDetailSection(
                'Chief Complaint', consultation.chiefComplaint!),
          if (consultation.diagnosis != null)
            _buildDetailSection('Diagnosis', consultation.diagnosis!),
          if (consultation.treatment != null)
            _buildDetailSection('Treatment Plan', consultation.treatment!),
          if (consultation.prescriptions != null &&
              consultation.prescriptions!.isNotEmpty)
            _buildDetailSection(
                'Prescriptions', consultation.prescriptions!.join(', ')),
          if (consultation.notes != null)
            _buildDetailSection('Notes', consultation.notes!),
          if (consultation.followUpDate != null)
            _buildDetailSection('Follow-up', consultation.followUpDate!),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  Widget _buildDetailSection(String title, String content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: AppTextStyles.caption.copyWith(
                  color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(content, style: AppTextStyles.bodyMedium),
        ],
      ),
    );
  }

  // ---------------- Prescriptions: now derived from REAL consultation data ----------------
  // Each consultation that has a non-empty `prescriptions` list becomes one
  // "prescription record" tied to that visit/doctor/date — no more fake sample data.
  Widget _buildPrescriptionsTab() {
    return StreamBuilder<List<ConsultationModel>>(
      stream: _firestoreService.getPatientConsultations(_currentUser!.id),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: AppColors.primary));
        }

        var withPrescriptions = (snapshot.data ?? [])
            .where((c) => c.prescriptions != null && c.prescriptions!.isNotEmpty)
            .toList();

        if (_searchQuery.isNotEmpty) {
          withPrescriptions = withPrescriptions.where((c) {
            final haystack =
                [c.doctorName, ...(c.prescriptions ?? [])].join(' ').toLowerCase();
            return haystack.contains(_searchQuery);
          }).toList();
        }

        if (withPrescriptions.isEmpty) {
          return _buildEmptyState(
            icon: Icons.medication_outlined,
            title: _searchQuery.isNotEmpty
                ? 'No matching prescriptions'
                : 'No prescriptions yet',
            subtitle: _searchQuery.isNotEmpty
                ? 'Try a different search term'
                : 'Prescriptions from your consultations will appear here',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(24),
          itemCount: withPrescriptions.length,
          itemBuilder: (context, index) {
            return _buildPrescriptionCard(withPrescriptions[index]);
          },
        );
      },
    );
  }

  Widget _buildPrescriptionCard(ConsultationModel consultation) {
    // A prescription is considered "active" if the consultation happened
    // within the last 30 days — simple, real, no hardcoded fake status.
    final isActive =
        DateTime.now().difference(consultation.consultationDate).inDays <= 30;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.cardGreen.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.medication,
                    color: AppColors.cardGreen, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(consultation.diagnosis ?? 'Consultation',
                        style: AppTextStyles.bodyMedium
                            .copyWith(fontWeight: FontWeight.w600)),
                    Text(_formatDate(consultation.consultationDate),
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.textSecondary)),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isActive
                      ? AppColors.success.withValues(alpha: 0.1)
                      : AppColors.grey300,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isActive ? 'Recent' : 'Past',
                  style: AppTextStyles.caption.copyWith(
                    color:
                        isActive ? AppColors.success : AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 24),
          Text('Prescribed by ${consultation.doctorName}',
              style: AppTextStyles.caption
                  .copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          ...consultation.prescriptions!
              .map((med) => _buildMedicationItem(med)),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _showRefillRequestDialog(consultation),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Refill Request'),
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMedicationItem(String medicationText) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.grey100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.circle, size: 8, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(medicationText,
                style: AppTextStyles.bodyMedium
                    .copyWith(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 64, color: AppColors.grey400),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyLarge
                    .copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Text(subtitle,
                textAlign: TextAlign.center,
                style:
                    AppTextStyles.bodySmall.copyWith(color: AppColors.textHint)),
          ],
        ),
      ),
    );
  }

  void _showRefillRequestDialog(ConsultationModel consultation) {
    final medications = consultation.prescriptions ?? [];
    final selectedMeds = <String>{};

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.cardGreen.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.medication, color: AppColors.cardGreen),
              ),
              const SizedBox(width: 12),
              const Text('Refill Request'),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Select which medication(s) from Dr. ${consultation.doctorName}\'s '
                  'prescription you\'d like refilled:',
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                ...medications.map((med) {
                  final isSelected = selectedMeds.contains(med);
                  return CheckboxListTile(
                    value: isSelected,
                    title: Text(med, style: AppTextStyles.bodyMedium),
                    activeColor: AppColors.primary,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (checked) {
                      setDialogState(() {
                        if (checked == true) {
                          selectedMeds.add(med);
                        } else {
                          selectedMeds.remove(med);
                        }
                      });
                    },
                  );
                }),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: selectedMeds.isEmpty
                  ? null
                  : () async {
                      try {
                        await _firestoreService.createRefillRequest(
                          patientId: _currentUser!.id,
                          patientName: _currentUser!.fullName,
                          consultationId: consultation.id,
                          doctorId: consultation.doctorId,
                          doctorName: consultation.doctorName,
                          medications: selectedMeds.toList(),
                        );
                        if (context.mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                  'Refill request submitted for ${selectedMeds.length} medication(s)'),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Failed to submit request: $e'),
                              backgroundColor: AppColors.error,
                            ),
                          );
                        }
                      }
                    },
              icon: const Icon(Icons.send, size: 18),
              label: Text('Submit Request (${selectedMeds.length})'),
              style: ElevatedButton.styleFrom(
                backgroundColor: selectedMeds.isEmpty
                    ? AppColors.grey400
                    : AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}