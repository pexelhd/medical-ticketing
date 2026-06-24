import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../utils/colors.dart';
import '../../widgets/ai_chat_overlay.dart';
import '../../utils/text_styles.dart';
import '../../widgets/dashboard_tile.dart';
import '../../widgets/sidebar_item.dart';
import 'profile_screen.dart';
import 'queue_screen.dart';
import 'appointments_screen.dart';
import 'records_screen.dart';
import 'notifications_screen.dart';

class PatientHomeScreen extends StatefulWidget {
  const PatientHomeScreen({super.key});

  @override
  State<PatientHomeScreen> createState() => _PatientHomeScreenState();
}

class _PatientHomeScreenState extends State<PatientHomeScreen> {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();
  UserModel? _currentUser;
  int _selectedNavIndex = 0;
  bool _isSidebarExpanded = true;
  int _unreadNotifications = 0;
  bool _hasActiveTicket = false;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final user = await _authService.getCurrentUserData();
    if (user != null && mounted) {
      setState(() => _currentUser = user);

      // Real unread-notifications badge (live stream)
      _firestoreService.getUnreadNotificationsCount(user.id).listen((count) {
        if (mounted) setState(() => _unreadNotifications = count);
      });

      // Real "active ticket" badge — true only if the patient currently
      // has an open queue ticket, instead of a hardcoded number.
      final activeTicket = await _firestoreService.getPatientActiveTicket(user.id);
      if (mounted) setState(() => _hasActiveTicket = activeTicket != null);
    }
  }

  List<_NavItem> get _navItems => [
        _NavItem(icon: Icons.dashboard_outlined, label: 'Dashboard'),
        _NavItem(icon: Icons.person_outline, label: 'My Profile'),
        _NavItem(
          icon: Icons.confirmation_number_outlined,
          label: 'Queue & Tickets',
          badgeCount: _hasActiveTicket ? 1 : null,
        ),
        _NavItem(icon: Icons.calendar_today_outlined, label: 'Appointments'),
        _NavItem(icon: Icons.folder_outlined, label: 'Medical Records'),
        _NavItem(
          icon: Icons.notifications_outlined,
          label: 'Notifications',
          badgeCount: _unreadNotifications > 0 ? _unreadNotifications : null,
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 800;

    if (isMobile) {
      _isSidebarExpanded = false;
    }

    return Scaffold(
      body: AiChatOverlay(
        role: 'patient',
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
                      child: _buildMainContent(),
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
        color: AppColors.primary,
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Row(
            children: [
              Image.asset(
                'assets/images/logo.png',
                height: 36,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    height: 36,
                    width: 36,
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.local_hospital,
                      color: AppColors.primary,
                      size: 24,
                    ),
                  );
                },
              ),
              const SizedBox(width: 12),
              Text(
                'Medical Ticketing System',
                style: AppTextStyles.h5.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const Spacer(),
          Row(
            children: [
              Stack(
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications_outlined,
                        color: AppColors.white),
                    onPressed: () => _navigateTo(const NotificationsScreen()),
                  ),
                  if (_unreadNotifications > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: AppColors.accent,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$_unreadNotifications',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.white,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                offset: const Offset(0, 44),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                onSelected: (value) {
                  if (value == 'profile') {
                    _navigateTo(const ProfileScreen());
                  } else if (value == 'logout') {
                    _authService.logout();
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'profile',
                    child: Row(children: [
                      Icon(Icons.person_outline, size: 18),
                      SizedBox(width: 8),
                      Text('My Profile'),
                    ]),
                  ),
                  const PopupMenuItem(
                    value: 'logout',
                    child: Row(children: [
                      Icon(Icons.logout, size: 18),
                      SizedBox(width: 8),
                      Text('Logout'),
                    ]),
                  ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: AppColors.accent,
                        child: Text(
                          _currentUser?.initials ?? 'U',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _currentUser?.fullName ?? 'User',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.white,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.keyboard_arrow_down,
                        color: AppColors.white,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: _isSidebarExpanded ? 220 : 60,
      decoration: const BoxDecoration(
        color: AppColors.secondary,
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            child: IconButton(
              icon: Icon(
                _isSidebarExpanded ? Icons.menu_open : Icons.menu,
                color: AppColors.white,
              ),
              onPressed: () {
                setState(() {
                  _isSidebarExpanded = !_isSidebarExpanded;
                });
              },
            ),
          ),
          const Divider(color: AppColors.secondaryLight, height: 1),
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
                    setState(() {
                      _selectedNavIndex = index;
                    });
                    _handleNavigation(index);
                  },
                );
              },
            ),
          ),
          const Divider(color: AppColors.secondaryLight, height: 1),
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
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right,
                  size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 4),
              Text('Dashboard',
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 16),

          // Friendly welcome banner — copy now nudges toward the core
          // ticketing action instead of a generic greeting.
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.primaryLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome back, ${_currentUser?.firstName ?? 'there'} 👋',
                        style: AppTextStyles.h4.copyWith(color: AppColors.white),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _hasActiveTicket
                            ? 'You have an active queue ticket — tap below to check your status.'
                            : 'Need to see a doctor today? Get your queue ticket to get started.',
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: AppColors.white.withValues(alpha: 0.9)),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _navigateTo(const QueueScreen()),
                  icon: Icon(_hasActiveTicket
                      ? Icons.confirmation_number
                      : Icons.add_circle_outline),
                  label: Text(_hasActiveTicket ? 'View Ticket' : 'Get Ticket'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.white,
                    foregroundColor: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildDashboardGrid(),
        ],
      ),
    );
  }

  Widget _buildDashboardGrid() {
    final tiles = [
      _TileData(
        Icons.confirmation_number_outlined,
        _hasActiveTicket ? 'My Active Ticket' : 'Get a Ticket',
        AppColors.cardRed,
        badgeCount: _hasActiveTicket ? 1 : null,
      ),
      _TileData(
          Icons.receipt_long_outlined, 'Ticket History', AppColors.cardYellow),
      _TileData(Icons.calendar_today_outlined, 'Book Appointment',
          AppColors.cardBlue),
      _TileData(
          Icons.event_note_outlined, 'My Appointments', AppColors.cardTeal),
      _TileData(Icons.folder_outlined, 'Medical Records', AppColors.cardGreen),
      _TileData(Icons.person_outline, 'My Profile', AppColors.cardIndigo),
      _TileData(
        Icons.notifications_outlined,
        'Notifications',
        AppColors.cardOrange,
        badgeCount: _unreadNotifications > 0 ? _unreadNotifications : null,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        int crossAxisCount = 5;
        if (constraints.maxWidth < 1000) crossAxisCount = 4;
        if (constraints.maxWidth < 800) crossAxisCount = 3;
        if (constraints.maxWidth < 600) crossAxisCount = 2;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.1,
          ),
          itemCount: tiles.length,
          itemBuilder: (context, index) {
            final tile = tiles[index];
            return DashboardTile(
              icon: tile.icon,
              label: tile.label,
              backgroundColor: tile.color,
              badgeCount: tile.badgeCount,
              onTap: () => _handleTileTap(tile.label),
            );
          },
        );
      },
    );
  }

  void _handleNavigation(int index) {
    switch (index) {
      case 0:
        return;
      case 1:
        _navigateTo(const ProfileScreen());
        break;
      case 2:
        _navigateTo(const QueueScreen());
        break;
      case 3:
        _navigateTo(const AppointmentsScreen());
        break;
      case 4:
        _navigateTo(const RecordsScreen());
        break;
      case 5:
        _navigateTo(const NotificationsScreen());
        break;
    }
  }

  void _handleTileTap(String label) {
    switch (label) {
      case 'My Active Ticket':
      case 'Get a Ticket':
      case 'Ticket History':
        _navigateTo(const QueueScreen());
        break;
      case 'Book Appointment':
      case 'My Appointments':
        _navigateTo(const AppointmentsScreen());
        break;
      case 'Medical Records':
        _navigateTo(const RecordsScreen());
        break;
      case 'My Profile':
        _navigateTo(const ProfileScreen());
        break;
      case 'Notifications':
        _navigateTo(const NotificationsScreen());
        break;
    }
  }

  void _navigateTo(Widget screen) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => screen),
    );
    // Refresh badges when coming back (e.g. after cancelling a ticket
    // or reading notifications) so the sidebar/tiles reflect reality.
    _loadUserData();
  }
}

class _NavItem {
  final IconData icon;
  final String label;
  final int? badgeCount;

  _NavItem({
    required this.icon,
    required this.label,
    this.badgeCount,
  });
}

class _TileData {
  final IconData icon;
  final String label;
  final Color color;
  final int? badgeCount;

  _TileData(this.icon, this.label, this.color, {this.badgeCount});
}