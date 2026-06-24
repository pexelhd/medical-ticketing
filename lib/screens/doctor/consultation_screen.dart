import 'package:flutter/material.dart';
import '../../models/consultation_model.dart';
import '../../models/ticket_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../utils/colors.dart';
import '../../widgets/ai_chat_overlay.dart';
import '../../utils/text_styles.dart';
import '../../widgets/custom_text_field.dart';

class ConsultationScreen extends StatefulWidget {
  // Pre-selected patient passed from the home screen's "Accept Patient" action.
  // The queue stream still loads the sidebar but won't overwrite this selection.
  final Map<String, dynamic>? patient;
  const ConsultationScreen({super.key, this.patient});

  @override
  State<ConsultationScreen> createState() => _ConsultationScreenState();
}

class _ConsultationScreenState extends State<ConsultationScreen>
    with SingleTickerProviderStateMixin {
  final FirestoreService _firestoreService = FirestoreService();
  final AuthService _authService = AuthService();
  late TabController _tabController;
  UserModel? _currentUser;
  Map<String, dynamic>? _currentPatient;
  List<Map<String, dynamic>> _queuePatients = [];

  // Form controllers — all data written to Firestore on Complete Consultation.
  final _chiefComplaintController = TextEditingController();
  final _diagnosisController = TextEditingController();
  final _assessmentController = TextEditingController();
  final _treatmentController = TextEditingController();
  List<String> _prescriptions = [];
  List<String> _labOrders = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    if (widget.patient != null) {
      _currentPatient = widget.patient;
    }
    _loadData();
  }

  Future<void> _loadData() async {
    final user = await _authService.getCurrentUserData();
    if (mounted && user != null) {
      setState(() => _currentUser = user);
      _loadPatientQueue();
    }
  }

  void _loadPatientQueue() {
    if (_currentUser == null) return;
    _firestoreService.getDoctorTickets(_currentUser!.id).listen((tickets) {
      if (mounted) {
        setState(() {
          _queuePatients = tickets
              .where((t) =>
                  t.status == TicketStatus.called ||
                  t.status == TicketStatus.inProgress)
              .map((t) => {
                    'id': t.id,
                    'patientId': t.patientId,
                    'queue': t.queueNumber.toString().padLeft(2, '0'),
                    'name': t.patientName,
                    'complaint': t.chiefComplaint ?? 'General Consultation',
                    'urgent': t.priority == TicketPriority.emergency,
                    'ticketModel': t,
                  })
              .toList();
          if (_currentPatient == null && _queuePatients.isNotEmpty) {
            _currentPatient = _queuePatients.first;
          }
        });
      }
    });
  }

  void _selectPatient(Map<String, dynamic> patient) {
    setState(() {
      _currentPatient = patient;
      _prescriptions = [];
      _labOrders = [];
      _chiefComplaintController.clear();
      _diagnosisController.clear();
      _assessmentController.clear();
      _treatmentController.clear();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _chiefComplaintController.dispose();
    _diagnosisController.dispose();
    _assessmentController.dispose();
    _treatmentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.grey100,
      appBar: AppBar(
        backgroundColor: AppColors.cardBlue,
        foregroundColor: AppColors.white,
        title: const Text('Consultation'),
        actions: [
          TextButton.icon(
            onPressed: _completeConsultation,
            icon: const Icon(Icons.check_circle, color: AppColors.white),
            label: const Text('Complete',
                style: TextStyle(color: AppColors.white)),
          ),
        ],
      ),
      body: AiChatOverlay(
        role: 'doctor',
        child: Row(
          children: [
            // Patient Queue Sidebar
          Container(
            width: 280,
            color: AppColors.white,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  color: AppColors.grey100,
                  child: Row(
                    children: [
                      Text('Patient Queue',
                          style: AppTextStyles.bodyMedium
                              .copyWith(fontWeight: FontWeight.w600)),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                            color: AppColors.cardOrange.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12)),
                        child: Text('${_queuePatients.length}',
                            style: AppTextStyles.caption.copyWith(
                                color: AppColors.cardOrange,
                                fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: _queuePatients.length,
                    itemBuilder: (context, index) {
                      final patient = _queuePatients[index];
                      final isSelected =
                          _currentPatient?['id'] == patient['id'];
                      return _buildQueueItem(patient, isSelected);
                    },
                  ),
                ),
              ],
            ),
          ),
          // Main Consultation Area
          Expanded(
            child: _currentPatient != null
                ? _buildConsultationArea()
                : _buildEmptyState(),
          ),
        ],
        ),
      ),
    );
  }

  Widget _buildQueueItem(Map<String, dynamic> patient, bool isSelected) {
    return InkWell(
      onTap: () => _selectPatient(patient),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.cardBlue.withValues(alpha: 0.1) : null,
          border: Border(
              left: BorderSide(
                  color: isSelected ? AppColors.cardBlue : Colors.transparent,
                  width: 3)),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                  color: AppColors.cardBlue.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8)),
              child: Center(
                  child: Text(patient['queue'],
                      style: AppTextStyles.bodySmall.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.cardBlue))),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: Text(patient['name'],
                              style: AppTextStyles.bodySmall
                                  .copyWith(fontWeight: FontWeight.w600),
                              overflow: TextOverflow.ellipsis)),
                      if (patient['urgent'] == true)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                              color: AppColors.error,
                              borderRadius: BorderRadius.circular(2)),
                          child: Text('!',
                              style: AppTextStyles.caption.copyWith(
                                  color: AppColors.white, fontSize: 10)),
                        ),
                    ],
                  ),
                  Text(patient['complaint'],
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textSecondary),
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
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
          Icon(Icons.people_outline, size: 64, color: AppColors.grey400),
          const SizedBox(height: 16),
          Text('No patient selected',
              style: AppTextStyles.bodyLarge
                  .copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          Text('Select a patient from the queue to start consultation',
              style:
                  AppTextStyles.bodySmall.copyWith(color: AppColors.textHint)),
        ],
      ),
    );
  }

  Widget _buildConsultationArea() {
    final ticket = _currentPatient!['ticketModel'] as TicketModel?;
    final vitalSigns = ticket?.vitalSigns;
    return Column(
      children: [
        // Patient Header
        Container(
          padding: const EdgeInsets.all(20),
          color: AppColors.white,
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: AppColors.cardBlue.withValues(alpha: 0.1),
                child: Text(_currentPatient!['name'][0],
                    style:
                        AppTextStyles.h4.copyWith(color: AppColors.cardBlue)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(_currentPatient!['name'], style: AppTextStyles.h5),
                        if (_currentPatient!['urgent'] == true) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                                color: AppColors.error,
                                borderRadius: BorderRadius.circular(4)),
                            child: Text('URGENT',
                                style: AppTextStyles.caption
                                    .copyWith(color: AppColors.white)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('Queue #${_currentPatient!['queue']}',
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.textSecondary)),
                  ],
                ),
              ),
              if (vitalSigns != null && vitalSigns.isNotEmpty) ...[
                const SizedBox(width: 8),
                _buildVitalChip('Vitals', vitalSigns),
              ],
            ],
          ),
        ),
        // Tabs
        Container(
          color: AppColors.white,
          child: TabBar(
            controller: _tabController,
            labelColor: AppColors.cardBlue,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.cardBlue,
            tabs: const [
              Tab(text: 'Consultation'),
              Tab(text: 'Medical History'),
              Tab(text: 'Documents'),
            ],
          ),
        ),
        // Tab Content
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildConsultationTab(),
              _buildHistoryTab(),
              _buildDocumentsTab(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVitalChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      constraints: const BoxConstraints(maxWidth: 200),
      decoration: BoxDecoration(
          color: AppColors.grey100, borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: AppTextStyles.caption
                  .copyWith(color: AppColors.textSecondary)),
          Text(value,
              style: AppTextStyles.bodySmall
                  .copyWith(fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _buildConsultationTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left Column — Notes & Diagnosis
          Expanded(
            flex: 2,
            child: Column(
              children: [
                _buildFormCard('Chief Complaint',
                    child: CustomTextField(
                      controller: _chiefComplaintController,
                      maxLines: 2,
                      hintText: _currentPatient?['complaint'] ?? '',
                      backgroundColor: AppColors.white,
                      textColor: AppColors.textPrimary,
                    )),
                const SizedBox(height: 16),
                _buildFormCard('Diagnosis',
                    child: CustomTextField(
                      controller: _diagnosisController,
                      maxLines: 3,
                      hintText: 'Enter diagnosis...',
                      backgroundColor: AppColors.white,
                      textColor: AppColors.textPrimary,
                    )),
                const SizedBox(height: 16),
                _buildFormCard('Assessment & Notes',
                    child: CustomTextField(
                      controller: _assessmentController,
                      maxLines: 4,
                      hintText: 'Enter assessment and medical notes...',
                      backgroundColor: AppColors.white,
                      textColor: AppColors.textPrimary,
                    )),
                const SizedBox(height: 16),
                _buildFormCard('Treatment Plan',
                    child: CustomTextField(
                      controller: _treatmentController,
                      maxLines: 3,
                      hintText: 'Enter treatment plan...',
                      backgroundColor: AppColors.white,
                      textColor: AppColors.textPrimary,
                    )),
                if (_prescriptions.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _buildFormCard('Prescriptions (${_prescriptions.length})',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: _prescriptions
                            .map((p) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text('• $p',
                                      style: AppTextStyles.bodySmall),
                                ))
                            .toList(),
                      )),
                ],
                if (_labOrders.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _buildFormCard('Lab Orders (${_labOrders.length})',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: _labOrders
                            .map((o) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text('• $o',
                                      style: AppTextStyles.bodySmall),
                                ))
                            .toList(),
                      )),
                ],
              ],
            ),
          ),
          const SizedBox(width: 20),
          // Right Column — Actions
          Expanded(
            child: Column(
              children: [
                _buildActionCard('Prescription', Icons.medication,
                    AppColors.cardPurple, _showPrescriptionDialog),
                const SizedBox(height: 12),
                _buildActionCard('Lab Order', Icons.science, AppColors.cardCyan,
                    _showLabOrderDialog),
                const SizedBox(height: 12),
                _buildActionCard('Medical Certificate', Icons.description,
                    AppColors.cardOrange, _showCertificateDialog),
                const SizedBox(height: 12),
                _buildActionCard('Follow-up', Icons.event, AppColors.cardGreen,
                    _showFollowUpDialog),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _completeConsultation,
                    icon: const Icon(Icons.check_circle),
                    label: const Text('Complete Consultation'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard(String title, {required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: AppColors.white, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: AppTextStyles.bodyMedium
                  .copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildActionCard(
      String title, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: AppColors.white, borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Text(title,
                style: AppTextStyles.bodyMedium
                    .copyWith(fontWeight: FontWeight.w600)),
            const Spacer(),
            Icon(Icons.arrow_forward_ios,
                size: 16, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }

  // ==================== TABS ====================

  Widget _buildHistoryTab() {
    final patientId = _currentPatient?['patientId'] as String?;
    if (patientId == null || patientId.isEmpty) {
      return Center(
          child: Text('No patient selected',
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary)));
    }
    return StreamBuilder<List<ConsultationModel>>(
      stream: _firestoreService.getPatientConsultations(patientId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: AppColors.primary));
        }
        final consultations = snapshot.data ?? [];
        if (consultations.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.history, size: 64, color: AppColors.grey400),
                const SizedBox(height: 16),
                Text('No medical history on record',
                    style: AppTextStyles.bodyLarge
                        .copyWith(color: AppColors.textSecondary)),
              ],
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: consultations.length,
          itemBuilder: (_, i) => _buildHistoryCard(consultations[i]),
        );
      },
    );
  }

  Widget _buildHistoryCard(ConsultationModel c) {
    final date =
        '${c.consultationDate.month}/${c.consultationDate.day}/${c.consultationDate.year}';
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: AppColors.white, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(c.diagnosis ?? 'Consultation',
                    style: AppTextStyles.bodyMedium
                        .copyWith(fontWeight: FontWeight.w600)),
              ),
              Text(date,
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 4),
          Text(c.doctorName,
              style:
                  AppTextStyles.caption.copyWith(color: AppColors.cardBlue)),
          if (c.notes != null && c.notes!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(c.notes!,
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary)),
          ],
          if (c.prescriptions != null && c.prescriptions!.isNotEmpty) ...[
            const Divider(height: 20),
            Text('Prescriptions:',
                style:
                    AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            ...c.prescriptions!
                .map((p) => Text('• $p', style: AppTextStyles.bodySmall)),
          ],
          if (c.labOrders != null && c.labOrders!.isNotEmpty) ...[
            const Divider(height: 20),
            Text('Lab Orders:',
                style:
                    AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            ...c.labOrders!
                .map((o) => Text('• $o', style: AppTextStyles.bodySmall)),
          ],
        ],
      ),
    );
  }

  Widget _buildDocumentsTab() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_outlined, size: 64, color: AppColors.grey400),
          const SizedBox(height: 16),
          Text('Document management coming soon',
              style: AppTextStyles.bodyLarge
                  .copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          Text('Lab results, imaging, and uploaded files will appear here.',
              style:
                  AppTextStyles.bodySmall.copyWith(color: AppColors.textHint)),
        ],
      ),
    );
  }

  // ==================== ACTION DIALOGS ====================

  void _showPrescriptionDialog() async {
    final medController = TextEditingController();
    final doseController = TextEditingController();
    final daysController = TextEditingController();
    final instrController = TextEditingController();
    String? selectedFrequency;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Prescription'),
          content: SizedBox(
            width: 500,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                        child: CustomTextField(
                            controller: medController,
                            hintText: 'Medication name',
                            backgroundColor: AppColors.inputBackground,
                            textColor: AppColors.inputText)),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 100,
                      child: CustomTextField(
                          controller: doseController,
                          hintText: 'mg',
                          backgroundColor: AppColors.inputBackground,
                          textColor: AppColors.inputText,
                          keyboardType: TextInputType.number),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                        child: DropdownButtonFormField<String>(
                            initialValue: selectedFrequency,
                            dropdownColor: AppColors.inputBackground,
                            style:
                                const TextStyle(color: AppColors.inputText),
                            decoration: const InputDecoration(
                                labelText: 'Frequency',
                                hintText: 'Select frequency'),
                            items: [
                              'Once daily',
                              'Twice daily',
                              'Three times daily',
                              'As needed'
                            ]
                                .map((e) => DropdownMenuItem(
                                    value: e,
                                    child: Text(e,
                                        style: const TextStyle(
                                            color: AppColors.inputText))))
                                .toList(),
                            onChanged: (v) =>
                                setDialogState(() => selectedFrequency = v))),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 100,
                      child: CustomTextField(
                          controller: daysController,
                          hintText: 'Days',
                          backgroundColor: AppColors.inputBackground,
                          textColor: AppColors.inputText,
                          keyboardType: TextInputType.number),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                CustomTextField(
                    controller: instrController,
                    hintText: 'Instructions (e.g., take after meals)',
                    maxLines: 2,
                    backgroundColor: AppColors.inputBackground,
                    textColor: AppColors.inputText),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.cardPurple),
                child: const Text('Add Prescription')),
          ],
        ),
      ),
    );

    final med = medController.text.trim();
    final dose = doseController.text.trim();
    final days = daysController.text.trim();
    final instr = instrController.text.trim();
    medController.dispose();
    doseController.dispose();
    daysController.dispose();
    instrController.dispose();

    if (confirmed != true || med.isEmpty) return;

    final parts = <String>[med];
    if (dose.isNotEmpty) parts.add('${dose}mg');
    if (selectedFrequency != null) parts.add(selectedFrequency!);
    if (days.isNotEmpty) parts.add('$days days');
    if (instr.isNotEmpty) parts.add(instr);

    if (mounted) {
      setState(() => _prescriptions.add(parts.join(' — ')));
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Prescription added — saves on completion')));
    }
  }

  void _showLabOrderDialog() async {
    final List<String> selectedTests = [];
    String? selectedPriority;
    final instructionsController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Order Laboratory Tests'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Select Tests:',
                    style: AppTextStyles.bodyMedium
                        .copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    'CBC',
                    'Urinalysis',
                    'Lipid Profile',
                    'FBS',
                    'HbA1c',
                    'Liver Panel',
                    'Kidney Panel',
                    'Thyroid Panel'
                  ]
                      .map((test) => FilterChip(
                          label: Text(test),
                          selected: selectedTests.contains(test),
                          selectedColor:
                              AppColors.cardCyan.withValues(alpha: 0.2),
                          checkmarkColor: AppColors.cardCyan,
                          onSelected: (selected) {
                            setDialogState(() {
                              if (selected) {
                                selectedTests.add(test);
                              } else {
                                selectedTests.remove(test);
                              }
                            });
                          }))
                      .toList(),
                ),
                const SizedBox(height: 16),
                TextField(
                    controller: instructionsController,
                    style: const TextStyle(color: AppColors.inputText),
                    decoration: const InputDecoration(
                        labelText: 'Special Instructions',
                        hintText: 'Enter any special instructions'),
                    maxLines: 2),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                    initialValue: selectedPriority,
                    dropdownColor: AppColors.inputBackground,
                    style: const TextStyle(color: AppColors.inputText),
                    decoration: const InputDecoration(
                        labelText: 'Priority', hintText: 'Select priority'),
                    items: ['Routine', 'Urgent', 'STAT']
                        .map((e) => DropdownMenuItem(
                            value: e,
                            child: Text(e,
                                style: const TextStyle(
                                    color: AppColors.inputText))))
                        .toList(),
                    onChanged: (v) =>
                        setDialogState(() => selectedPriority = v)),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            ElevatedButton(
                onPressed: selectedTests.isEmpty
                    ? null
                    : () => Navigator.pop(ctx, true),
                style:
                    ElevatedButton.styleFrom(backgroundColor: AppColors.cardCyan),
                child: const Text('Order Tests')),
          ],
        ),
      ),
    );

    final instr = instructionsController.text.trim();
    instructionsController.dispose();

    if (confirmed != true || selectedTests.isEmpty) return;

    final orders = selectedTests.map((test) {
      final meta = <String>[];
      if (selectedPriority != null) meta.add(selectedPriority!);
      if (instr.isNotEmpty) meta.add(instr);
      return meta.isEmpty ? test : '$test (${meta.join(', ')})';
    }).toList();

    if (mounted) {
      setState(() => _labOrders.addAll(orders));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              '${selectedTests.length} test(s) added — saves on completion')));
    }
  }

  void _showCertificateDialog() async {
    String? selectedType;
    DateTime? validFrom;
    DateTime? validUntil;
    final remarksController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Issue Medical Certificate'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                    initialValue: selectedType,
                    dropdownColor: AppColors.inputBackground,
                    style: const TextStyle(color: AppColors.inputText),
                    decoration: const InputDecoration(
                        labelText: 'Certificate Type',
                        hintText: 'Select type'),
                    items: [
                      'Medical Certificate',
                      'Fit to Work',
                      'Medical Clearance',
                      'Sick Leave'
                    ]
                        .map((e) => DropdownMenuItem(
                            value: e,
                            child: Text(e,
                                style: const TextStyle(
                                    color: AppColors.inputText))))
                        .toList(),
                    onChanged: (v) => setDialogState(() => selectedType = v)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: DateTime.now(),
                            firstDate: DateTime.now()
                                .subtract(const Duration(days: 30)),
                            lastDate: DateTime.now()
                                .add(const Duration(days: 365)),
                          );
                          if (picked != null) {
                            setDialogState(() => validFrom = picked);
                          }
                        },
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Valid From',
                            labelStyle: const TextStyle(
                                color: AppColors.textSecondary),
                            prefixIcon: const Icon(Icons.calendar_today,
                                color: AppColors.textSecondary),
                            filled: true,
                            fillColor: AppColors.grey100,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide.none),
                          ),
                          child: Text(
                            validFrom == null
                                ? 'Select date'
                                : '${validFrom!.month}/${validFrom!.day}/${validFrom!.year}',
                            style: TextStyle(
                              color: validFrom == null
                                  ? AppColors.textHint
                                  : AppColors.textPrimary,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: DateTime.now()
                                .add(const Duration(days: 3)),
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now()
                                .add(const Duration(days: 365)),
                          );
                          if (picked != null) {
                            setDialogState(() => validUntil = picked);
                          }
                        },
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Valid Until',
                            labelStyle: const TextStyle(
                                color: AppColors.textSecondary),
                            prefixIcon: const Icon(Icons.calendar_today,
                                color: AppColors.textSecondary),
                            filled: true,
                            fillColor: AppColors.grey100,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide.none),
                          ),
                          child: Text(
                            validUntil == null
                                ? 'Select date'
                                : '${validUntil!.month}/${validUntil!.day}/${validUntil!.year}',
                            style: TextStyle(
                              color: validUntil == null
                                  ? AppColors.textHint
                                  : AppColors.textPrimary,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                    controller: remarksController,
                    style: const TextStyle(
                        color: AppColors.textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      labelText: 'Purpose / Remarks',
                      labelStyle:
                          const TextStyle(color: AppColors.textSecondary),
                      hintText: 'Enter purpose or remarks',
                      hintStyle:
                          const TextStyle(color: AppColors.textHint),
                      filled: true,
                      fillColor: AppColors.grey100,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none),
                    ),
                    maxLines: 3),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            ElevatedButton(
                onPressed: selectedType == null
                    ? null
                    : () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.cardOrange),
                child: const Text('Issue Certificate')),
          ],
        ),
      ),
    );

    final remarks = remarksController.text.trim();
    remarksController.dispose();

    if (confirmed != true || selectedType == null) return;

    final fromStr = validFrom != null
        ? '${validFrom!.month}/${validFrom!.day}/${validFrom!.year}'
        : 'today';
    final untilStr = validUntil != null
        ? '${validUntil!.month}/${validUntil!.day}/${validUntil!.year}'
        : '';

    final note = [
      'Certificate: $selectedType',
      if (untilStr.isNotEmpty) 'Valid: $fromStr – $untilStr',
      if (remarks.isNotEmpty) 'Remarks: $remarks',
    ].join(' | ');

    if (mounted) {
      setState(() {
        final existing = _assessmentController.text.trim();
        _assessmentController.text =
            existing.isEmpty ? note : '$existing\n$note';
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text('Certificate recorded in notes — saves on completion')));
    }
  }

  void _showFollowUpDialog() async {
    if (_currentPatient == null || _currentUser == null) return;
    DateTime? selectedDate;
    String? selectedTime;
    final reasonController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Schedule Follow-up'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate:
                          DateTime.now().add(const Duration(days: 7)),
                      firstDate: DateTime.now(),
                      lastDate:
                          DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      setDialogState(() => selectedDate = picked);
                    }
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Recommended Date',
                      labelStyle:
                          const TextStyle(color: AppColors.textSecondary),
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
                      labelStyle:
                          const TextStyle(color: AppColors.textSecondary),
                      prefixIcon: const Icon(Icons.access_time,
                          color: AppColors.textSecondary),
                      hintText: 'Select time',
                      filled: true,
                      fillColor: AppColors.grey100,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none),
                    ),
                    items: [
                      '9:00 AM',
                      '10:00 AM',
                      '11:00 AM',
                      '2:00 PM',
                      '3:00 PM',
                      '4:00 PM'
                    ]
                        .map((e) => DropdownMenuItem(
                            value: e,
                            child: Text(e,
                                style: const TextStyle(
                                    color: AppColors.textPrimary))))
                        .toList(),
                    onChanged: (v) =>
                        setDialogState(() => selectedTime = v)),
                const SizedBox(height: 12),
                TextField(
                    controller: reasonController,
                    style: const TextStyle(
                        color: AppColors.textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      labelText: 'Reason for Follow-up',
                      labelStyle:
                          const TextStyle(color: AppColors.textSecondary),
                      hintText: 'Enter reason',
                      hintStyle:
                          const TextStyle(color: AppColors.textHint),
                      filled: true,
                      fillColor: AppColors.grey100,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none),
                    ),
                    maxLines: 2),
              ],
            ),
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
                    backgroundColor: AppColors.cardGreen),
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
        patientId: _currentPatient!['patientId'] as String,
        patientName: _currentPatient!['name'] as String,
        doctorId: _currentUser!.id,
        doctorName: _currentUser!.fullName,
        appointmentDate: selectedDate!,
        timeSlot: selectedTime!,
        reason: reason.isEmpty ? null : reason,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Follow-up appointment scheduled')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to schedule follow-up: $e')));
      }
    }
  }

  // ==================== COMPLETE ====================

  void _completeConsultation() {
    if (_currentPatient == null) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Complete Consultation'),
        content: Text(
            'Complete consultation for ${_currentPatient!['name']}? '
            'All notes, prescriptions, and lab orders will be saved to Firestore.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final ticketId = _currentPatient!['id'] as String?;
              final patientId = _currentPatient!['patientId'] as String?;
              final navigator = Navigator.of(ctx);
              final messenger = ScaffoldMessenger.of(context);

              navigator.pop();

              if (ticketId != null &&
                  patientId != null &&
                  _currentUser != null) {
                try {
                  await _firestoreService.createConsultation(
                    ticketId: ticketId,
                    patientId: patientId,
                    patientName: _currentPatient!['name'] as String,
                    doctorId: _currentUser!.id,
                    doctorName: _currentUser!.fullName,
                    chiefComplaint:
                        _chiefComplaintController.text.trim().isEmpty
                            ? _currentPatient!['complaint'] as String?
                            : _chiefComplaintController.text.trim(),
                    diagnosis: _diagnosisController.text.trim().isEmpty
                        ? null
                        : _diagnosisController.text.trim(),
                    treatment: _treatmentController.text.trim().isEmpty
                        ? null
                        : _treatmentController.text.trim(),
                    notes: _assessmentController.text.trim().isEmpty
                        ? null
                        : _assessmentController.text.trim(),
                    prescriptions: _prescriptions.isEmpty
                        ? null
                        : List.of(_prescriptions),
                    labOrders:
                        _labOrders.isEmpty ? null : List.of(_labOrders),
                  );
                  await _firestoreService.completeTicket(ticketId);
                } catch (e) {
                  if (mounted) {
                    messenger
                        .showSnackBar(SnackBar(content: Text('Error: $e')));
                  }
                  return;
                }
              }

              if (!mounted) return;
              setState(() {
                _queuePatients.removeWhere((p) => p['id'] == ticketId);
                _currentPatient = _queuePatients.isNotEmpty
                    ? _queuePatients.first
                    : null;
                _prescriptions = [];
                _labOrders = [];
                _chiefComplaintController.clear();
                _diagnosisController.clear();
                _assessmentController.clear();
                _treatmentController.clear();
              });
              messenger.showSnackBar(const SnackBar(
                  content: Text('Consultation completed successfully')));
            },
            style:
                ElevatedButton.styleFrom(backgroundColor: AppColors.success),
            child: const Text('Complete'),
          ),
        ],
      ),
    );
  }
}
