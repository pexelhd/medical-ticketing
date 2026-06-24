import 'package:flutter/material.dart';
import '../../models/audit_log_model.dart';
import '../../services/firestore_service.dart';
import '../../utils/colors.dart';
import '../../widgets/ai_chat_overlay.dart';
import '../../utils/text_styles.dart';

class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key});

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  String _selectedCategory = 'All';
  String _selectedDateRange = 'Today';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.grey100,
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1A2E),
        foregroundColor: AppColors.white,
        title: const Text('Audit Log'),
        actions: [
          IconButton(
              icon: const Icon(Icons.download),
              onPressed: _exportLogs,
              tooltip: 'Export Logs'),
          const SizedBox(width: 8),
        ],
      ),
      body: AiChatOverlay(
        role: 'admin',
        child: Column(
          children: [
            // Filters
            Container(
            padding: const EdgeInsets.all(16),
            color: AppColors.white,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: InputDecoration(
                      hintText: 'Search logs...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none),
                      filled: true,
                      fillColor: AppColors.grey100,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                _buildFilterDropdown(
                    'Category',
                    _selectedCategory,
                    [
                      'All',
                      'Login',
                      'Medical Records',
                      'Ticketing',
                      'User Management'
                    ],
                    (v) => setState(() => _selectedCategory = v!)),
                const SizedBox(width: 16),
                _buildFilterDropdown(
                    'Date Range',
                    _selectedDateRange,
                    [
                      'Today',
                      'Yesterday',
                      'Last 7 Days',
                      'Last 30 Days',
                      'Custom'
                    ],
                    (v) => setState(() => _selectedDateRange = v!)),
              ],
            ),
          ),
          // Stats + log list — both derived from the same live stream
          Expanded(
            child: StreamBuilder<List<AuditLogModel>>(
              stream: _firestoreService.getAuditLogs(limit: 50),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                      child:
                          CircularProgressIndicator(color: AppColors.primary));
                }

                final allLogs = snapshot.data ?? [];

                final loginCount = allLogs
                    .where((l) =>
                        l.action == AuditAction.userLogin ||
                        l.action == AuditAction.userLogout)
                    .length;
                final recordCount = allLogs
                    .where((l) =>
                        l.action == AuditAction.consultationCreated ||
                        l.action == AuditAction.consultationUpdated)
                    .length;
                final ticketCount = allLogs
                    .where((l) =>
                        l.action == AuditAction.ticketCreated ||
                        l.action == AuditAction.ticketUpdated ||
                        l.action == AuditAction.ticketCompleted ||
                        l.action == AuditAction.ticketCancelled)
                    .length;

                final filtered = allLogs.where((log) {
                  final q = _searchQuery.toLowerCase();
                  final matchesSearch = q.isEmpty ||
                      log.description.toLowerCase().contains(q) ||
                      log.userName.toLowerCase().contains(q);
                  final matchesCategory = _selectedCategory == 'All' ||
                      _matchesCategory(log.action, _selectedCategory);
                  return matchesSearch && matchesCategory;
                }).toList();

                return Column(
                  children: [
                    // Stats chips computed from loaded logs
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 16),
                      child: Row(
                        children: [
                          _buildStatChip('Total Logs', '${allLogs.length}',
                              AppColors.cardBlue),
                          const SizedBox(width: 16),
                          _buildStatChip('Login Events', '$loginCount',
                              AppColors.cardGreen),
                          const SizedBox(width: 16),
                          _buildStatChip('Record Changes', '$recordCount',
                              AppColors.cardOrange),
                          const SizedBox(width: 16),
                          _buildStatChip('Ticket Changes', '$ticketCount',
                              AppColors.cardPurple),
                        ],
                      ),
                    ),
                    // Filtered log list
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(
                              child: Text('No audit logs found',
                                  style: AppTextStyles.bodyMedium.copyWith(
                                      color: AppColors.textSecondary)))
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 24),
                              itemCount: filtered.length,
                              itemBuilder: (context, index) =>
                                  _buildLogCard(filtered[index]),
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
          ],
        ),
      ),
    );
  }

  bool _matchesCategory(AuditAction action, String category) {
    switch (category) {
      case 'Login':
        return action == AuditAction.userLogin ||
            action == AuditAction.userLogout;
      case 'Medical Records':
        return action == AuditAction.consultationCreated ||
            action == AuditAction.consultationUpdated;
      case 'Ticketing':
        return action == AuditAction.ticketCreated ||
            action == AuditAction.ticketUpdated ||
            action == AuditAction.ticketCompleted ||
            action == AuditAction.ticketCancelled;
      case 'User Management':
        return action == AuditAction.userCreated ||
            action == AuditAction.userUpdated ||
            action == AuditAction.userDeleted;
      default:
        return false;
    }
  }

  Widget _buildFilterDropdown(String label, String value, List<String> items,
      Function(String?) onChanged) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
          color: AppColors.grey100, borderRadius: BorderRadius.circular(8)),
      child: DropdownButton<String>(
        value: value,
        underline: const SizedBox(),
        items: items
            .map((i) => DropdownMenuItem(value: i, child: Text(i)))
            .toList(),
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildStatChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8)),
      child: Row(
        children: [
          Text(value,
              style: AppTextStyles.bodyMedium
                  .copyWith(fontWeight: FontWeight.bold, color: color)),
          const SizedBox(width: 8),
          Text(label, style: AppTextStyles.caption.copyWith(color: color)),
        ],
      ),
    );
  }

  Widget _buildLogCard(AuditLogModel log) {
    final color = _getActionColor(log.action);
    final icon = _getActionIcon(log.action);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: AppColors.white, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4)),
                      child: Text(log.action.name.toUpperCase(),
                          style: AppTextStyles.caption.copyWith(
                              color: color, fontWeight: FontWeight.w600)),
                    ),
                    const Spacer(),
                    Text(_formatTimestamp(log.createdAt),
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.textHint)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(log.description,
                    style: AppTextStyles.bodyMedium
                        .copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.person_outline,
                        size: 14, color: AppColors.textHint),
                    const SizedBox(width: 4),
                    Text(log.userName,
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.textSecondary)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _getActionColor(AuditAction action) {
    switch (action) {
      case AuditAction.userLogin:
        return AppColors.cardGreen;
      case AuditAction.userLogout:
        return AppColors.cardBlue;
      case AuditAction.userCreated:
        return AppColors.cardGreen;
      case AuditAction.userUpdated:
        return AppColors.cardOrange;
      case AuditAction.userDeleted:
        return AppColors.error;
      case AuditAction.ticketCreated:
        return AppColors.cardPurple;
      case AuditAction.ticketUpdated:
        return AppColors.cardOrange;
      case AuditAction.ticketCompleted:
        return AppColors.success;
      case AuditAction.ticketCancelled:
        return AppColors.error;
      case AuditAction.consultationCreated:
        return AppColors.cardCyan;
      case AuditAction.consultationUpdated:
        return AppColors.cardOrange;
      default:
        return AppColors.grey500;
    }
  }

  IconData _getActionIcon(AuditAction action) {
    switch (action) {
      case AuditAction.userLogin:
        return Icons.login;
      case AuditAction.userLogout:
        return Icons.logout;
      case AuditAction.userCreated:
        return Icons.person_add;
      case AuditAction.userUpdated:
        return Icons.edit;
      case AuditAction.userDeleted:
        return Icons.person_remove;
      case AuditAction.ticketCreated:
        return Icons.confirmation_number;
      case AuditAction.ticketUpdated:
        return Icons.edit;
      case AuditAction.ticketCompleted:
        return Icons.check_circle;
      case AuditAction.ticketCancelled:
        return Icons.cancel;
      case AuditAction.consultationCreated:
        return Icons.medical_services;
      case AuditAction.consultationUpdated:
        return Icons.edit_note;
      default:
        return Icons.info;
    }
  }

  String _formatTimestamp(DateTime dt) {
    return '${dt.month}/${dt.day}/${dt.year} '
        '${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
  }

  void _exportLogs() {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Exporting audit logs...')));
  }
}
