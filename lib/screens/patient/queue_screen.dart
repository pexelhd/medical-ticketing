import 'package:flutter/material.dart';
import '../../models/ticket_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../utils/colors.dart';
import '../../widgets/ai_chat_overlay.dart';
import '../../utils/text_styles.dart';
import '../../widgets/custom_text_field.dart';

class QueueScreen extends StatefulWidget {
  const QueueScreen({super.key});

  @override
  State<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends State<QueueScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final FirestoreService _firestoreService = FirestoreService();
  final AuthService _authService = AuthService();
  final TextEditingController _chiefComplaintController = TextEditingController();
  UserModel? _currentUser;
  TicketModel? _activeTicket;
  bool _isLoading = true;
  bool _isCreatingTicket = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  Future<void> _loadData() async {
    final user = await _authService.getCurrentUserData();
    if (user != null && mounted) {
      final activeTicket =
          await _firestoreService.getPatientActiveTicket(user.id);
      setState(() {
        _currentUser = user;
        _activeTicket = activeTicket;
        _isLoading = false;
      });
    } else {
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _chiefComplaintController.dispose();
    super.dispose();
  }

  Future<void> _createTicket() async {
    if (_currentUser == null) return;
    final complaint = _chiefComplaintController.text.trim();
    if (complaint.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Please enter your reason for visit.'),
        backgroundColor: AppColors.error,
      ));
      return;
    }

    setState(() {
      _isCreatingTicket = true;
    });

    try {
      final ticket = await _firestoreService.createTicket(
        patientId: _currentUser!.id,
        patientName: _currentUser!.fullName,
        chiefComplaint: complaint,
      );

      if (!mounted) return;
      setState(() {
        _activeTicket = ticket;
        _isCreatingTicket = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Ticket #${ticket.queueNumber} created successfully.'),
        backgroundColor: AppColors.success,
      ));
    } catch (e) {
      if (mounted) {
        setState(() => _isCreatingTicket = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to create ticket: $e'),
          backgroundColor: AppColors.error,
        ));
      }
    }
  }

  // ---------------- Unified status color/icon — single source of truth ----------------
  // Used everywhere on this screen so "Waiting" / "Called" / "In Consultation"
  // always carry the exact same color, instead of two different mappings
  // that used to disagree with each other.
  Color _statusColor(TicketStatus status) {
    switch (status) {
      case TicketStatus.waiting:
        return AppColors.cardBlue;
      case TicketStatus.called:
        return AppColors.accent;
      case TicketStatus.inProgress:
        return AppColors.primary;
      case TicketStatus.completed:
        return AppColors.success;
      case TicketStatus.cancelled:
      case TicketStatus.noShow:
        return AppColors.error;
    }
  }

  IconData _statusIcon(TicketStatus status) {
    switch (status) {
      case TicketStatus.waiting:
        return Icons.hourglass_top;
      case TicketStatus.called:
        return Icons.notifications_active;
      case TicketStatus.inProgress:
        return Icons.medical_services;
      case TicketStatus.completed:
        return Icons.check_circle;
      case TicketStatus.cancelled:
      case TicketStatus.noShow:
        return Icons.cancel;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.grey100,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        title: Text('Queue & Tickets',
            style: AppTextStyles.h5.copyWith(color: AppColors.textPrimary)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          tabs: const [
            Tab(text: 'Current Queue'),
            Tab(text: 'Ticket History'),
          ],
        ),
      ),
      body: AiChatOverlay(
        role: 'patient',
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary))
            : TabBarView(
                controller: _tabController,
                children: [
                  _buildCurrentQueueTab(),
                  _buildTicketHistoryTab(),
                ],
              ),
      ),
    );
  }

  Widget _buildCurrentQueueTab() {
    if (_activeTicket == null) {
      return _buildNoActiveTicket();
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          _buildActiveQueueCard(),
          const SizedBox(height: 24),
          _buildQueueStatusCard(),
          const SizedBox(height: 24),
          _buildQueueProgressCard(),
        ],
      ),
    );
  }

  Widget _buildNoActiveTicket() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.confirmation_number_outlined,
                  size: 56, color: AppColors.primary),
            ),
            const SizedBox(height: 24),
            Text('No Active Ticket',
                style: AppTextStyles.h5.copyWith(color: AppColors.textPrimary)),
            const SizedBox(height: 8),
            Text(
              'Create your queue ticket below so the nurse can process you.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 24),
            CustomTextField(
              controller: _chiefComplaintController,
              maxLines: 6,
              hintText: 'Describe your symptoms or reason for consultation',
              backgroundColor: AppColors.white,
              textColor: AppColors.textPrimary,
              hintColor: AppColors.textSecondary,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isCreatingTicket ? null : _createTicket,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isCreatingTicket
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: AppColors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text('Create Ticket'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveQueueCard() {
    final status = _activeTicket!.status;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Text('Your Queue Number',
              style: AppTextStyles.bodyLarge
                  .copyWith(color: AppColors.white.withValues(alpha: 0.9))),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 24),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              '${_activeTicket!.queueNumber}',
              style: AppTextStyles.h1.copyWith(
                fontSize: 56,
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: _statusColor(status),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_statusIcon(status), color: AppColors.white, size: 18),
                const SizedBox(width: 8),
                Text(_activeTicket!.statusDisplay,
                    style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.white, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQueueStatusCard() {
    final ticket = _activeTicket!;
    return Container(
      padding: const EdgeInsets.all(20),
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
          Text('Ticket Details', style: AppTextStyles.h6),
          const SizedBox(height: 16),
          _buildDetailRow('Ticket ID', ticket.id.substring(0, 8).toUpperCase()),
          if (ticket.chiefComplaint != null &&
              ticket.chiefComplaint!.isNotEmpty)
            _buildDetailRow('Reason', ticket.chiefComplaint!),
          if (ticket.assignedDoctorName != null)
            _buildDetailRow('Doctor', ticket.assignedDoctorName!),
          _buildDetailRow('Date', _formatDate(ticket.createdAt)),
          _buildDetailRow('Time Issued', _formatTime(ticket.createdAt)),
          const Divider(height: 24),
          if (ticket.status == TicketStatus.waiting ||
              ticket.status == TicketStatus.called)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _cancelTicket(ticket.id),
                icon: const Icon(Icons.cancel_outlined, size: 18),
                label: const Text('Cancel Ticket'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _cancelTicket(String ticketId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Ticket'),
        content: const Text('Are you sure you want to cancel this ticket?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _firestoreService.cancelTicket(ticketId);
      setState(() => _activeTicket = null);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ticket cancelled'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary)),
          Flexible(
            child: Text(value,
                style: AppTextStyles.bodyMedium
                    .copyWith(fontWeight: FontWeight.w600),
                textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }

  Widget _buildQueueProgressCard() {
    final ticket = _activeTicket!;
    final isIssued = true;
    final isWaiting = ticket.status == TicketStatus.waiting ||
        ticket.status == TicketStatus.called ||
        ticket.status == TicketStatus.inProgress ||
        ticket.status == TicketStatus.completed;
    final isCalled = ticket.status == TicketStatus.called ||
        ticket.status == TicketStatus.inProgress ||
        ticket.status == TicketStatus.completed;
    final isInProgress = ticket.status == TicketStatus.inProgress ||
        ticket.status == TicketStatus.completed;
    final isCompleted = ticket.status == TicketStatus.completed;

    return Container(
      padding: const EdgeInsets.all(20),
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
          Text('Queue Progress', style: AppTextStyles.h6),
          const SizedBox(height: 20),
          _buildProgressStep('Ticket Issued', _formatTime(ticket.createdAt),
              isIssued, isWaiting),
          _buildProgressStep('Waiting in Queue', '', isWaiting, isCalled),
          _buildProgressStep(
              'Called',
              ticket.calledAt != null ? _formatTime(ticket.calledAt!) : '',
              isCalled,
              isInProgress),
          _buildProgressStep('In Consultation', '', isInProgress, isCompleted),
          _buildProgressStep(
              'Completed',
              ticket.completedAt != null
                  ? _formatTime(ticket.completedAt!)
                  : '',
              isCompleted,
              false),
        ],
      ),
    );
  }

  Widget _buildProgressStep(
      String title, String time, bool isCompleted, bool hasLine) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: isCompleted ? AppColors.primary : AppColors.grey300,
                shape: BoxShape.circle,
              ),
              child: isCompleted
                  ? const Icon(Icons.check, color: AppColors.white, size: 14)
                  : null,
            ),
            if (title != 'Completed')
              Container(
                width: 2,
                height: 40,
                color: hasLine ? AppColors.primary : AppColors.grey300,
              ),
          ],
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight:
                        isCompleted ? FontWeight.w600 : FontWeight.normal,
                    color: isCompleted
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
                if (time.isNotEmpty)
                  Text(time,
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTicketHistoryTab() {
    if (_currentUser == null) {
      return const Center(child: Text('Please log in to view history'));
    }

    return StreamBuilder<List<TicketModel>>(
      stream: _firestoreService.getPatientTickets(_currentUser!.id),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: AppColors.primary));
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline,
                    size: 48, color: AppColors.error),
                const SizedBox(height: 12),
                Text('Failed to load ticket history',
                    style: AppTextStyles.bodyMedium
                        .copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: 4),
                Text('${snapshot.error}',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textHint),
                    textAlign: TextAlign.center),
              ],
            ),
          );
        }

        final tickets = snapshot.data ?? [];

        if (tickets.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.history, size: 64, color: AppColors.grey300),
                const SizedBox(height: 16),
                Text('No ticket history',
                    style: AppTextStyles.bodyLarge
                        .copyWith(color: AppColors.textSecondary)),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(24),
          itemCount: tickets.length,
          itemBuilder: (context, index) {
            final ticket = tickets[index];
            return _buildTicketHistoryItem(ticket);
          },
        );
      },
    );
  }

  Widget _buildTicketHistoryItem(TicketModel ticket) {
    final statusColor = _statusColor(ticket.status);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${ticket.queueNumber}',
              style: AppTextStyles.h6.copyWith(color: statusColor),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ticket.chiefComplaint ?? 'General Consultation',
                    style: AppTextStyles.bodyMedium
                        .copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                if (ticket.assignedDoctorName != null)
                  Text(ticket.assignedDoctorName!,
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textSecondary)),
                Text(_formatDate(ticket.createdAt),
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              ticket.statusDisplay,
              style: AppTextStyles.caption
                  .copyWith(color: statusColor, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  String _formatTime(DateTime date) {
    final hour =
        date.hour > 12 ? date.hour - 12 : (date.hour == 0 ? 12 : date.hour);
    final period = date.hour >= 12 ? 'PM' : 'AM';
    return '$hour:${date.minute.toString().padLeft(2, '0')} $period';
  }
}