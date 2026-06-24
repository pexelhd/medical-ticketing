import 'package:flutter/material.dart';
import '../../models/consultation_model.dart';
import '../../models/ticket_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../utils/colors.dart';
import '../../widgets/ai_chat_overlay.dart';
import '../../utils/text_styles.dart';
import '../../widgets/dashboard_tile.dart';
import '../../widgets/sidebar_item.dart';
import '../../widgets/info_card.dart';
import 'consultation_screen.dart';
import 'patient_records_screen.dart';

class DoctorHomeScreen extends StatefulWidget {
  const DoctorHomeScreen({super.key});

  @override
  State<DoctorHomeScreen> createState() => _DoctorHomeScreenState();
}

class _DoctorHomeScreenState extends State<DoctorHomeScreen> {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();
  UserModel? _currentUser;
  int _selectedNavIndex = 0;
  bool _isSidebarExpanded = true;
  bool _isAvailable = true;
  int _waitingCount = 0;
  int _consultedToday = 0;
  int _inProgressCount = 0;
  List<TicketModel> _myPatients = [];
  List<ConsultationModel> _recentConsultations = [];
  bool _sidebarInitialized = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final user = await _authService.getCurrentUserData();
    if (user != null && mounted) {
      setState(() {
        _currentUser = user;
        _isAvailable = user.isAvailable;
      });
      // Listen to tickets assigned to this doctor
      _firestoreService.getDoctorTickets(user.id).listen((tickets) {
        if (mounted) {
          setState(() {
            _myPatients = tickets
                .where((t) =>
                    t.status == TicketStatus.called ||
                    t.status == TicketStatus.inProgress)
                .take(5)
                .toList();
            _waitingCount =
                tickets.where((t) => t.status == TicketStatus.called).length;
            _inProgressCount = tickets
                .where((t) => t.status == TicketStatus.inProgress)
                .length;
            _consultedToday =
                tickets.where((t) => t.status == TicketStatus.completed).length;
          });
        }
      });
      _firestoreService.getDoctorConsultations(user.id).listen((consultations) {
        if (mounted) {
          setState(() =>
              _recentConsultations = consultations.take(3).toList());
        }
      });
    }
  }

  List<_NavItem> get _navItems => [
    _NavItem(icon: Icons.dashboard_outlined, label: 'Dashboard'),
    _NavItem(
        icon: Icons.people_outlined,
        label: 'Patient Queue',
        badgeCount: _waitingCount),
    _NavItem(icon: Icons.folder_outlined, label: 'Patient Records'),
  ];

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 1200;
    final isMobile = screenWidth < 800;

    if (isMobile && !_sidebarInitialized) {
      _isSidebarExpanded = false;
      _sidebarInitialized = true;
    }

    return Scaffold(
      body: AiChatOverlay(
        role: 'doctor',
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: Row(
                children: [
                  _buildSidebar(),
                  Expanded(
                    child: Container(
                      color: AppColors.grey100,
                      child: Row(
                        children: [
                          Expanded(
                              flex: isSmallScreen ? 1 : 3,
                              child: _buildMainContent()),
                          if (!isMobile)
                            SizedBox(
                                width: isSmallScreen ? 280 : 320,
                                child: _buildRightPanel()),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: AppColors.cardBlue,
        boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))
        ],
      ),
      child: Row(
        children: [
          Row(
            children: [
              Image.asset('assets/images/logo.png',
                  height: 36,
                  errorBuilder: (_, __, ___) => const Icon(Icons.local_hospital,
                      color: AppColors.white, size: 36)),
              const SizedBox(width: 12),
              Text('Medical Ticketing',
                  style: AppTextStyles.h5.copyWith(color: AppColors.white)),
              Container(
                margin: const EdgeInsets.only(left: 12),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(4)),
                child: Text('DOCTOR',
                    style: AppTextStyles.caption.copyWith(
                        color: AppColors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const Spacer(),
          GestureDetector(
            onTap: _toggleAvailability,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                  color: (_isAvailable ? AppColors.success : AppColors.error)
                      .withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: _isAvailable
                          ? AppColors.success
                          : AppColors.error,
                      width: 1)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                          color: _isAvailable
                              ? AppColors.success
                              : AppColors.error,
                          shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text(
                    _isAvailable ? 'Available' : 'Not Available',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.white),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.keyboard_arrow_down,
                      color: AppColors.white, size: 14),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
                color: AppColors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20)),
            child: Row(
              children: [
                const CircleAvatar(
                    radius: 14,
                    backgroundColor: AppColors.white,
                    child: Icon(Icons.person,
                        size: 18, color: AppColors.cardBlue)),
                const SizedBox(width: 8),
                Text('Dr. ${_currentUser?.fullName ?? 'Doctor'}',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.white)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: _isSidebarExpanded ? 220 : 60,
      decoration: const BoxDecoration(color: Color(0xFF1A3A5F)),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            child: IconButton(
              icon: Icon(_isSidebarExpanded ? Icons.menu_open : Icons.menu,
                  color: AppColors.white),
              onPressed: () =>
                  setState(() => _isSidebarExpanded = !_isSidebarExpanded),
            ),
          ),
          const Divider(color: Colors.white24, height: 1),
          Expanded(
            child: ListView.builder(
              itemCount: _navItems.length,
              itemBuilder: (context, index) {
                final item = _navItems[index];
                return SidebarItem(
                  icon: item.icon,
                  label: item.label,
                  isSelected: _selectedNavIndex == index,
                  isExpanded: _isSidebarExpanded,
                  badgeCount: item.badgeCount,
                  onTap: () {
                    setState(() => _selectedNavIndex = index);
                    _handleNavigation(index);
                  },
                );
              },
            ),
          ),
          const Divider(color: Colors.white24, height: 1),
          SidebarItem(
            icon: Icons.logout,
            label: 'Logout',
            isExpanded: _isSidebarExpanded,
            onTap: () async {
              await _authService.logout();
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildMainContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.home, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 4),
              Text('Home',
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary)),
              const Icon(Icons.chevron_right,
                  size: 16, color: AppColors.textSecondary),
              Text('Dashboard',
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                color: AppColors.cardBlue,
                borderRadius: BorderRadius.circular(8)),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '$_greeting, Dr. ${_currentUser?.lastName ?? 'Doctor'}!',
                          style: AppTextStyles.h4
                              .copyWith(color: AppColors.white)),
                      const SizedBox(height: 4),
                      Text(
                          'You have $_waitingCount patients waiting in your queue.',
                          style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.white.withValues(alpha: 0.9))),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(50)),
                  child: const Icon(Icons.medical_services,
                      color: AppColors.white, size: 32),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildStatsRow(),
          const SizedBox(height: 24),
          Text('Quick Actions', style: AppTextStyles.h6),
          const SizedBox(height: 16),
          _buildDashboardGrid(),
          const SizedBox(height: 24),
          _buildPatientQueue(),
        ],
      ),
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        Expanded(
            child: _buildStatCard('In Queue', '$_waitingCount',
                AppColors.cardOrange, Icons.people)),
        const SizedBox(width: 16),
        Expanded(
            child: _buildStatCard('Completed', '$_consultedToday',
                AppColors.success, Icons.check_circle)),
        const SizedBox(width: 16),
        Expanded(
            child: _buildStatCard('In Progress', '$_inProgressCount',
                AppColors.cardPurple, Icons.pending)),
      ],
    );
  }

  Widget _buildStatCard(
      String label, String value, Color color, IconData icon) {
    return Container(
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
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: AppTextStyles.h4.copyWith(color: color)),
              Text(label,
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardGrid() {
    final tiles = [
      _TileData(Icons.person_add, 'Accept Patient', AppColors.cardGreen),
      _TileData(Icons.assignment, 'New Diagnosis', AppColors.cardBlue),
      _TileData(Icons.medication, 'Write Prescription', AppColors.cardPurple),
      _TileData(Icons.description, 'Issue Certificate', AppColors.cardOrange),
      _TileData(Icons.science, 'Order Lab Test', AppColors.cardCyan),
      _TileData(Icons.search, 'Search Records', AppColors.cardIndigo),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        int crossAxisCount = constraints.maxWidth < 600 ? 2 : 3;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.3,
          ),
          itemCount: tiles.length,
          itemBuilder: (context, index) {
            final tile = tiles[index];
            return DashboardTile(
              icon: tile.icon,
              label: tile.label,
              backgroundColor: tile.color,
              onTap: () => _handleTileTap(tile.label),
            );
          },
        );
      },
    );
  }

  Widget _buildPatientQueue() {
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Patient Queue', style: AppTextStyles.h6),
              ElevatedButton.icon(
                onPressed: _myPatients.isEmpty
                    ? null
                    : () => _acceptPatientFromTip(_myPatients.first),
                icon: const Icon(Icons.person_add, size: 18),
                label: const Text('Accept Next'),
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.cardGreen),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_myPatients.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text('No patients are currently assigned to you.',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textSecondary)),
            )
          else
            ..._myPatients.map((ticket) => _buildQueuePatientRow(ticket)),
        ],
      ),
    );
  }

  Widget _buildQueuePatientRow(TicketModel ticket) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.grey100,
        borderRadius: BorderRadius.circular(8),
        border: ticket.priority == TicketPriority.emergency
            ? Border.all(color: AppColors.error)
            : null,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
                color: AppColors.cardBlue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8)),
            child: Center(
                child: Text(ticket.queueNumber.toString().padLeft(2, '0'),
                    style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.cardBlue))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(ticket.patientName,
                        style: AppTextStyles.bodyMedium
                            .copyWith(fontWeight: FontWeight.w600)),
                    if (ticket.priority == TicketPriority.emergency) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                            color: AppColors.error,
                            borderRadius: BorderRadius.circular(4)),
                        child: Text('URGENT',
                            style: AppTextStyles.caption.copyWith(
                                color: AppColors.white, fontSize: 10)),
                      ),
                    ],
                  ],
                ),
                Text(ticket.chiefComplaint ?? 'General consultation',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          IconButton(
            onPressed: () => _acceptPatientFromTip(ticket),
            icon: const Icon(Icons.arrow_forward_ios, size: 16),
            color: AppColors.cardBlue,
          ),
        ],
      ),
    );
  }

  Widget _buildRightPanel() {
    return Container(
      color: AppColors.grey100,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            InfoCard(
              title: 'Today\'s Schedule',
              child: Column(
                children: [
                  _buildScheduleItem('8:00 AM', 'OPD Start'),
                  _buildScheduleItem('12:00 PM', 'Lunch Break'),
                  _buildScheduleItem('1:00 PM', 'Resume OPD'),
                  _buildScheduleItem('5:00 PM', 'OPD End'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildRecentActivity(),
          ],
        ),
      ),
    );
  }

  Widget _buildScheduleItem(String time, String activity) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(time,
              style: AppTextStyles.caption.copyWith(
                  color: AppColors.cardBlue, fontWeight: FontWeight.w600)),
          const SizedBox(width: 12),
          Text(activity, style: AppTextStyles.bodySmall),
        ],
      ),
    );
  }

  Widget _buildRecentActivity() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: AppColors.white, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Recent Activity',
              style: AppTextStyles.bodyMedium
                  .copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          if (_recentConsultations.isEmpty)
            Text('No recent activity',
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textSecondary))
          else
            ..._recentConsultations.map((c) => _buildActivityItem(
                  c.diagnosis != null
                      ? 'Diagnosed: ${c.diagnosis}'
                      : 'Completed consultation',
                  c.patientName,
                  _timeAgo(c.consultationDate),
                )),
        ],
      ),
    );
  }

  String _timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  Widget _buildActivityItem(String action, String patient, String time) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 4),
            decoration: const BoxDecoration(
                color: AppColors.cardBlue, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(action, style: AppTextStyles.bodySmall),
                Text(patient,
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
          Text(time,
              style: AppTextStyles.caption.copyWith(color: AppColors.textHint)),
        ],
      ),
    );
  }

  void _toggleAvailability() async {
    if (_currentUser == null) return;
    final newValue = !_isAvailable;
    final label = newValue ? 'Available' : 'Not Available';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Availability'),
        content: Text(
            'Set your status to "$label"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                  backgroundColor:
                      newValue ? AppColors.success : AppColors.error),
              child: Text(label)),
        ],
      ),
    );

    if (confirmed != true) return;

    await _firestoreService.updateUser(
        _currentUser!.id, {'isAvailable': newValue});

    if (mounted) {
      setState(() => _isAvailable = newValue);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Status set to $label'),
          backgroundColor:
              newValue ? AppColors.success : AppColors.error));
    }
  }

  void _handleNavigation(int index) {
    switch (index) {
      case 0:
        return;
      case 1:
        _navigateTo(const ConsultationScreen());
        break;
      case 2:
        _navigateTo(const PatientRecordsScreen());
        break;
    }
  }

  void _handleTileTap(String label) {
    switch (label) {
      case 'Accept Patient':
      case 'New Diagnosis':
      case 'Write Prescription':
      case 'Issue Certificate':
      case 'Order Lab Test':
        _navigateTo(const ConsultationScreen());
        break;
      case 'Search Records':
        _navigateTo(const PatientRecordsScreen());
        break;
    }
  }

  void _acceptPatientFromTip(TicketModel ticket) async {
    if (_currentUser != null) {
      await _firestoreService.startConsultation(
        ticket.id,
        _currentUser!.id,
        _currentUser!.fullName,
      );
    }
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ConsultationScreen(patient: _mapFromTicket(ticket)),
      ),
    );
  }

  Map<String, dynamic> _mapFromTicket(TicketModel ticket) {
    return {
      'id': ticket.id,
      'patientId': ticket.patientId,
      'queue': ticket.queueNumber.toString().padLeft(2, '0'),
      'name': ticket.patientName,
      'complaint': ticket.chiefComplaint ?? 'General consultation',
      'urgent': ticket.priority == TicketPriority.emergency,
      'ticketModel': ticket,
    };
  }

  void _navigateTo(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }
}

class _NavItem {
  final IconData icon;
  final String label;
  final int? badgeCount;
  _NavItem({required this.icon, required this.label, this.badgeCount});
}

class _TileData {
  final IconData icon;
  final String label;
  final Color color;
  _TileData(this.icon, this.label, this.color);
}
