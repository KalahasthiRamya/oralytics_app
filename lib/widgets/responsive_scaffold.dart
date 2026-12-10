import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import '../providers/health_provider.dart';
import '../providers/theme_provider.dart';
import '../screens/chat_assistant_screen.dart';
import '../screens/dentist_appointment_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/login_screen.dart';
import '../screens/assessment_screen.dart';
import '../screens/oral_cancer_awareness_screen.dart';
import '../screens/community_stories_screen.dart';
import 'responsive_layout.dart';

class NavigationDestinationItem {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget screen;

  const NavigationDestinationItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.screen,
  });
}

class ResponsiveScaffold extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int>? onDestinationSelected;
  final Widget body;
  final String title;
  final List<Widget>? actions;
  final bool showFab;

  const ResponsiveScaffold({
    super.key,
    required this.selectedIndex,
    this.onDestinationSelected,
    required this.body,
    this.title = 'Oralytics',
    this.actions,
    this.showFab = true,
  });

  @override
  State<ResponsiveScaffold> createState() => _ResponsiveScaffoldState();
}

class _ResponsiveScaffoldState extends State<ResponsiveScaffold> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  void _onSelect(int index) {
    if (widget.onDestinationSelected != null) {
      widget.onDestinationSelected!(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final userProvider = context.watch<UserProvider>();
    final healthProvider = context.watch<HealthProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final isDesktop = ResponsiveLayout.isDesktop(context);
    final isTablet = ResponsiveLayout.isTablet(context);

    // Guard login
    if (!userProvider.isLoggedIn) {
      return const LoginScreen();
    }

    return Scaffold(
      key: _scaffoldKey,
      appBar: isDesktop
          ? null
          : AppBar(
              title: Text(
                widget.title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              centerTitle: !isTablet,
              leading: isTablet
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.menu_rounded),
                      onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                    ),
              actions: [
                if (widget.actions != null) ...widget.actions!,
                const SizedBox(width: 8),
              ],
            ),
      drawer: isDesktop ? null : _buildDrawer(context, userProvider, healthProvider, themeProvider),
      body: Row(
        children: [
          if (isDesktop)
            _buildDesktopSidebar(context, userProvider, healthProvider, themeProvider),
          if (isTablet)
            _buildTabletNavigationRail(context, userProvider, healthProvider),
          Expanded(
            child: Container(
              color: theme.scaffoldBackgroundColor,
              child: Column(
                children: [
                  if (isDesktop)
                    _buildDesktopHeader(context, userProvider, healthProvider, themeProvider),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 1400),
                        child: widget.body,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: widget.showFab && !isDesktop
          ? FloatingActionButton.extended(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ChatAssistantScreen()),
                );
              },
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const Text('AI Assistant'),
              backgroundColor: theme.colorScheme.primary,
              foregroundColor: Colors.white,
            )
          : null,
      bottomNavigationBar: (!isDesktop && !isTablet)
          ? _buildBottomNavigationBar(theme, userProvider)
          : null,
    );
  }

  Widget _buildDesktopHeader(
    BuildContext context,
    UserProvider userProvider,
    HealthProvider healthProvider,
    ThemeProvider themeProvider,
  ) {
    final theme = Theme.of(context);
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: theme.dividerColor.withValues(alpha: 0.1),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Text(
            widget.title,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          const Spacer(),
          // Health score pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Icon(Icons.favorite, color: theme.colorScheme.primary, size: 18),
                const SizedBox(width: 8),
                Text(
                  'Score: ${healthProvider.oralHealthScore}/100',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          // Profile Avatar & Name (Hidden on Recovery Center, Analytics & Progress, and Notifications)
          if (widget.selectedIndex != 1 &&
              widget.selectedIndex != 2 &&
              widget.selectedIndex != 5 &&
              !widget.title.toLowerCase().contains('recovery') &&
              !widget.title.toLowerCase().contains('analytics') &&
              !widget.title.toLowerCase().contains('progress') &&
              !widget.title.toLowerCase().contains('notification') &&
              !widget.title.toLowerCase().contains('alert')) ...[
            const SizedBox(width: 16),
            InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                );
              },
              borderRadius: BorderRadius.circular(24),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.2),
                    backgroundImage: (userProvider.avatarPath != null && userProvider.avatarPath!.isNotEmpty)
                        ? (kIsWeb
                            ? NetworkImage(userProvider.avatarPath!) as ImageProvider
                            : (File(userProvider.avatarPath!).existsSync()
                                ? FileImage(File(userProvider.avatarPath!))
                                : null))
                        : null,
                    child: (userProvider.avatarPath == null ||
                            userProvider.avatarPath!.isEmpty ||
                            (!kIsWeb && !File(userProvider.avatarPath!).existsSync()))
                        ? Text(
                            userProvider.name.isNotEmpty
                                ? userProvider.name[0].toUpperCase()
                                : 'U',
                            style: TextStyle(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    userProvider.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDesktopSidebar(
    BuildContext context,
    UserProvider userProvider,
    HealthProvider healthProvider,
    ThemeProvider themeProvider,
  ) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return Container(
      width: 270,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          right: BorderSide(
            color: theme.dividerColor.withValues(alpha: 0.1),
            width: 1,
          ),
        ),
      ),
      child: Column(
        children: [
          // Branding Logo Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primaryColor, const Color(0xFF4ADE80)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.clean_hands_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Oralytics',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: primaryColor,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const Text(
                        'Clinical Web App',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          const SizedBox(height: 12),
          // Main Navigation Items
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _buildSidebarNavItem(0, Icons.home_rounded, Icons.home_outlined, userProvider.tr('dashboard')),
                _buildSidebarNavItem(1, Icons.favorite_rounded, Icons.favorite_border_rounded, userProvider.tr('recovery_center')),
                _buildSidebarNavItem(2, Icons.bar_chart_rounded, Icons.bar_chart_outlined, userProvider.tr('analytics_progress')),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                  child: Text(
                    userProvider.tr('clinical_care'),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
                _buildSidebarActionItem(
                  Icons.auto_awesome_rounded,
                  userProvider.tr('ai_dental_assistant'),
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChatAssistantScreen())),
                ),
                _buildSidebarActionItem(
                  Icons.assignment_rounded,
                  'Oral Health Assessment',
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AssessmentScreen())),
                ),
                _buildSidebarActionItem(
                  Icons.health_and_safety_rounded,
                  'Oral Cancer Self-Check',
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OralCancerAwarenessScreen())),
                ),
                _buildSidebarActionItem(
                  Icons.groups_rounded,
                  'Community Stories',
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CommunityStoriesScreen())),
                ),
                _buildSidebarActionItem(
                  Icons.calendar_month_rounded,
                  userProvider.tr('dentist_appointments'),
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DentistAppointmentScreen())),
                ),
                _buildSidebarActionItem(
                  Icons.notifications_rounded,
                  userProvider.tr('notifications'),
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
                  badgeCount: healthProvider.unreadNotificationCount,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                  child: Text(
                    userProvider.tr('account'),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
                _buildSidebarActionItem(
                  Icons.person_rounded,
                  userProvider.tr('profile_security'),
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())),
                ),
              ],
            ),
          ),
          // Footer with Log Out
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              border: Border(
                top: BorderSide(
                  color: theme.dividerColor.withValues(alpha: 0.1),
                  width: 1,
                ),
              ),
            ),
            child: InkWell(
              onTap: () => userProvider.logout(),
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    const Icon(Icons.logout_rounded, size: 20, color: Colors.redAccent),
                    const SizedBox(width: 14),
                    Text(
                      userProvider.tr('log_out'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.redAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarNavItem(int index, IconData selectedIcon, IconData unselectedIcon, String label) {
    final isSelected = widget.selectedIndex == index;
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: InkWell(
        onTap: () => _onSelect(index),
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? primaryColor.withValues(alpha: 0.12) : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: isSelected
                ? Border.all(color: primaryColor.withValues(alpha: 0.3), width: 1)
                : null,
          ),
          child: Row(
            children: [
              Icon(
                isSelected ? selectedIcon : unselectedIcon,
                color: isSelected ? primaryColor : Colors.grey[600],
                size: 22,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected ? primaryColor : theme.textTheme.bodyMedium?.color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSidebarActionItem(
    IconData icon,
    String label,
    VoidCallback onTap, {
    int badgeCount = 0,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Icon(icon, color: Colors.grey[600], size: 20),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: theme.textTheme.bodyMedium?.color,
                  ),
                ),
              ),
              if (badgeCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabletNavigationRail(
    BuildContext context,
    UserProvider userProvider,
    HealthProvider healthProvider,
  ) {
    final theme = Theme.of(context);
    return NavigationRail(
      selectedIndex: widget.selectedIndex,
      onDestinationSelected: _onSelect,
      labelType: NavigationRailLabelType.selected,
      backgroundColor: theme.colorScheme.surface,
      leading: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Icon(Icons.clean_hands_rounded, color: theme.colorScheme.primary, size: 28),
      ),
      destinations: [
        NavigationRailDestination(
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home_rounded),
          label: Text(userProvider.tr('home')),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.favorite_border_rounded),
          selectedIcon: const Icon(Icons.favorite_rounded),
          label: Text(userProvider.tr('recovery')),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.bar_chart_outlined),
          selectedIcon: const Icon(Icons.bar_chart_rounded),
          label: Text(userProvider.tr('progress')),
        ),
      ],
    );
  }

  Widget _buildBottomNavigationBar(ThemeData theme, UserProvider userProvider) {
    final primaryColor = theme.colorScheme.primary;

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, -4),
          )
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildBottomNavItem(0, Icons.home_rounded, userProvider.tr('home'), theme, primaryColor),
              _buildBottomNavItem(1, Icons.favorite_rounded, userProvider.tr('recovery'), theme, primaryColor),
              _buildBottomNavItem(2, Icons.bar_chart_rounded, userProvider.tr('progress'), theme, primaryColor),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavItem(
    int index,
    IconData icon,
    String label,
    ThemeData theme,
    Color primaryColor,
  ) {
    final isSelected = widget.selectedIndex == index;

    return InkWell(
      onTap: () => _onSelect(index),
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? primaryColor.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isSelected ? primaryColor : Colors.grey,
            ),
            if (isSelected) ...[
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer(
    BuildContext context,
    UserProvider userProvider,
    HealthProvider healthProvider,
    ThemeProvider themeProvider,
  ) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return Drawer(
      child: Column(
        children: [
          UserAccountsDrawerHeader(
            accountName: Text(userProvider.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            accountEmail: Text(userProvider.email),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Colors.white,
              backgroundImage: (userProvider.avatarPath != null && userProvider.avatarPath!.isNotEmpty)
                  ? (kIsWeb
                      ? NetworkImage(userProvider.avatarPath!) as ImageProvider
                      : (File(userProvider.avatarPath!).existsSync()
                          ? FileImage(File(userProvider.avatarPath!))
                          : null))
                  : null,
              child: (userProvider.avatarPath == null ||
                      userProvider.avatarPath!.isEmpty ||
                      (!kIsWeb && !File(userProvider.avatarPath!).existsSync()))
                  ? Text(
                      userProvider.name.isNotEmpty ? userProvider.name[0].toUpperCase() : 'U',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: primaryColor),
                    )
                  : null,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [primaryColor, const Color(0xFF4ADE80)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                ListTile(
                  leading: const Icon(Icons.home_rounded),
                  title: Text(userProvider.tr('dashboard')),
                  selected: widget.selectedIndex == 0,
                  onTap: () {
                    Navigator.pop(context);
                    _onSelect(0);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.favorite_rounded),
                  title: Text(userProvider.tr('recovery_center')),
                  selected: widget.selectedIndex == 1,
                  onTap: () {
                    Navigator.pop(context);
                    _onSelect(1);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.bar_chart_rounded),
                  title: Text(userProvider.tr('analytics_progress')),
                  selected: widget.selectedIndex == 2,
                  onTap: () {
                    Navigator.pop(context);
                    _onSelect(2);
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.auto_awesome_rounded),
                  title: Text(userProvider.tr('ai_dental_assistant')),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const ChatAssistantScreen()));
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.assignment_rounded),
                  title: const Text('Oral Health Assessment'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const AssessmentScreen()));
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.health_and_safety_rounded),
                  title: const Text('Oral Cancer Self-Check'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const OralCancerAwarenessScreen()));
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.groups_rounded),
                  title: const Text('Community Stories'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const CommunityStoriesScreen()));
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.calendar_month_rounded),
                  title: Text(userProvider.tr('dentist_appointments')),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const DentistAppointmentScreen()));
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.notifications_rounded),
                  title: Row(
                    children: [
                      Expanded(child: Text(userProvider.tr('notifications'), overflow: TextOverflow.ellipsis)),
                      if (healthProvider.unreadNotificationCount > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.redAccent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${healthProvider.unreadNotificationCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.person_rounded),
                  title: Text(userProvider.tr('profile_security')),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen()));
                  },
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(themeProvider.isDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
            title: Text(themeProvider.isDarkMode ? userProvider.tr('light_mode') : userProvider.tr('dark_mode')),
            onTap: () => themeProvider.toggleTheme(),
          ),
          ListTile(
            leading: const Icon(Icons.logout_rounded, color: Colors.redAccent),
            title: Text(userProvider.tr('sign_out'), style: const TextStyle(color: Colors.redAccent)),
            onTap: () {
              Navigator.pop(context);
              userProvider.logout();
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
