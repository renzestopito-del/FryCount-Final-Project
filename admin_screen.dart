
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/auth_service.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  static const String baseUrl = 'http://127.0.0.1:8000';

  static const Color backgroundColor = Color(0xFF06383D);
  static const Color cardColor = Color(0xFF0B494C);
  static const Color accentColor = Color(0xFF00C99A);
  static const Color mutedColor = Color(0xFF9BB9B8);

  int selectedIndex = 0;

  bool _isCheckingAccess = true;
  bool _isLoadingStatistics = false;
  bool _isLoadingUsers = false;
  bool _isLoadingAnalyses = false;
  bool _isLoadingActivityLogs = false;
  bool _isLoadingSystemSettings = false;
bool _isSavingSystemSettings = false;

String? _systemSettingsError;

String _systemName = 'FryCount';
bool _allowRegistration = true;
double _confidenceThreshold = 0.350;
bool _notificationsEnabled = true;
  final Set<int> _updatingUserIds = {};

  String? _statisticsError;
  String? _usersError;
  String? _analysesError;
  String? _activityLogsError;

  int totalUsers = 0;
  int totalAnalyses = 0;
  int totalFarmers = 0;
  int totalAdmins = 0;
  int activeUsers = 0;
  int totalDetectedMilkfish = 0;
  int totalActivityLogs = 0;

  String systemStatus = 'Checking...';

  List<Map<String, dynamic>> users = [];
  List<Map<String, dynamic>> analyses = [];
  List<Map<String, dynamic>> activityLogs = [];

  final TextEditingController _userSearchController =
      TextEditingController();

  Timer? _searchDebounce;

  String _selectedRole = 'All';
  String _selectedStatus = 'All';

  final List<String> menuItems = [
    'Dashboard',
    'User Management',
    'Analysis Monitoring',
    'Activity Logs',
    'System Settings',
  ];

  final List<IconData> menuIcons = [
    Icons.dashboard_outlined,
    Icons.people_outline,
    Icons.analytics_outlined,
    Icons.history,
    Icons.settings_outlined,
  ];

  @override
  void initState() {
    super.initState();
    _verifyAdminSession();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _userSearchController.dispose();
    super.dispose();
  }

  // VERIFY ADMIN SESSION

  Future<void> _verifyAdminSession() async {
    final isVerified =
        await FryCountAuthService.verifyAdminAccess();

    if (!mounted) return;

    if (!isVerified) {
      FryCountAuthService.logout();

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/login',
        (route) => false,
      );

      return;
    }

    setState(() {
  _isCheckingAccess = false;
});

await _loadStatistics();
await _loadSystemSettings();
  }


Future<void> _loadSystemSettings() async {
  if (!mounted) return;

  setState(() {
    _isLoadingSystemSettings = true;
    _systemSettingsError = null;
  });

  try {
    final token = FryCountAuthService.accessToken;

    if (token == null) {
      throw Exception('Admin session expired. Please log in again.');
    }

    final response = await http.get(
      Uri.parse('$baseUrl/api/admin/system-settings'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final body = jsonDecode(response.body);

    if (response.statusCode != 200) {
      throw Exception(
        body['detail'] ?? 'Failed to load system settings.',
      );
    }

    if (!mounted) return;

    setState(() {
      _systemName = body['system_name']?.toString() ?? 'FryCount';
      _allowRegistration = body['allow_registration'] == true;
      _confidenceThreshold =
          double.tryParse(body['confidence_threshold'].toString()) ??
          0.350;
      _notificationsEnabled =
          body['notifications_enabled'] == true;
    });
  } catch (e) {
    if (!mounted) return;

    setState(() {
      _systemSettingsError = e.toString();
    });
  } finally {
    if (mounted) {
      setState(() {
        _isLoadingSystemSettings = false;
      });
    }
  }
}


Future<void> _saveSystemSettings() async {
  if (!mounted) return;

  setState(() {
    _isSavingSystemSettings = true;
    _systemSettingsError = null;
  });

  try {
    final token = FryCountAuthService.accessToken;

    if (token == null) {
      throw Exception('Admin session expired. Please log in again.');
    }

    final response = await http.put(
      Uri.parse('$baseUrl/api/admin/system-settings'),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'system_name': _systemName.trim(),
        'allow_registration': _allowRegistration,
        'confidence_threshold': _confidenceThreshold,
        'notifications_enabled': _notificationsEnabled,
      }),
    );

    final body = jsonDecode(response.body);

    if (response.statusCode != 200) {
      throw Exception(
        body['detail'] ?? 'Failed to save system settings.',
      );
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('System settings saved successfully!'),
      ),
    );
  } catch (e) {
    if (!mounted) return;

    setState(() {
      _systemSettingsError = e.toString();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Save failed: $e')),
    );
  } finally {
    if (mounted) {
      setState(() {
        _isSavingSystemSettings = false;
      });
    }
  }
}

  // LOAD ADMIN STATISTICS

  Future<void> _loadStatistics() async {
    if (!FryCountAuthService.isAuthenticated) return;

    setState(() {
      _isLoadingStatistics = true;
      _statisticsError = null;
    });

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/admin/statistics'),
        headers: FryCountAuthService.authHeaders,
      ).timeout(const Duration(seconds: 20));

      if (!mounted) return;

      final dynamic decoded = jsonDecode(response.body);

      if (response.statusCode == 401) {
        _handleUnauthorized();
        return;
      }

      if (response.statusCode == 403) {
        throw Exception('Administrator access required.');
      }

      if (response.statusCode != 200 ||
          decoded is! Map<String, dynamic> ||
          decoded['success'] != true) {
        throw Exception(
          decoded is Map
              ? decoded['detail']?.toString() ??
                  'Unable to retrieve statistics.'
              : 'Unable to retrieve statistics.',
        );
      }

      setState(() {
        totalUsers =
            (decoded['total_users'] as num?)?.toInt() ?? 0;

        totalAnalyses =
            (decoded['total_analyses'] as num?)?.toInt() ?? 0;

        totalFarmers =
            (decoded['total_farmers'] as num?)?.toInt() ?? 0;

        totalAdmins =
            (decoded['total_admins'] as num?)?.toInt() ?? 0;

        activeUsers =
            (decoded['active_users'] as num?)?.toInt() ?? 0;

        totalDetectedMilkfish =
            (decoded['total_detected_milkfish'] as num?)
                    ?.toInt() ??
                0;

        systemStatus =
            (decoded['system_status'] ?? 'Unknown').toString();
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _statisticsError =
            e.toString().replaceFirst('Exception: ', '');
        systemStatus = 'Unavailable';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingStatistics = false;
        });
      }
    }
  }

  // LOAD REGISTERED USERS

  Future<void> _loadUsers() async {
    if (!FryCountAuthService.isAuthenticated) return;

    setState(() {
      _isLoadingUsers = true;
      _usersError = null;
    });

    try {
      final query = <String, String>{
        'limit': '100',
        'offset': '0',
      };

      final search = _userSearchController.text.trim();

      if (search.isNotEmpty) {
        query['search'] = search;
      }

      if (_selectedRole != 'All') {
        query['role'] = _selectedRole.toLowerCase();
      }

      if (_selectedStatus != 'All') {
        query['is_active'] =
            _selectedStatus == 'Active' ? 'true' : 'false';
      }

      final uri = Uri.parse('$baseUrl/api/admin/users')
          .replace(queryParameters: query);

      final response = await http.get(
        uri,
        headers: FryCountAuthService.authHeaders,
      ).timeout(const Duration(seconds: 20));

      if (!mounted) return;

      final dynamic decoded = jsonDecode(response.body);

      if (response.statusCode == 401) {
        _handleUnauthorized();
        return;
      }

      if (response.statusCode == 403) {
        throw Exception('Administrator access required.');
      }

      if (response.statusCode != 200 ||
          decoded is! Map<String, dynamic> ||
          decoded['success'] != true) {
        throw Exception(
          decoded is Map
              ? decoded['detail']?.toString() ??
                  'Unable to retrieve registered users.'
              : 'Unable to retrieve registered users.',
        );
      }

      final dynamic records = decoded['users'];

      if (records is! List) {
        throw Exception('Invalid users response.');
      }

      setState(() {
        users = records
            .whereType<Map>()
            .map(
              (user) => Map<String, dynamic>.from(user),
            )
            .toList();
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _usersError =
            e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingUsers = false;
        });
      }
    }
  }

Future<void> _loadActivityLogs() async {
  if (!FryCountAuthService.isAuthenticated) return;

  setState(() {
    _isLoadingActivityLogs = true;
    _activityLogsError = null;
  });

  try {
    final uri = Uri.parse(
      '$baseUrl/api/admin/activity-logs',
    ).replace(
      queryParameters: const {
        'limit': '100',
        'offset': '0',
      },
    );

    final response = await http.get(
      uri,
      headers: FryCountAuthService.authHeaders,
    ).timeout(const Duration(seconds: 20));

    if (!mounted) return;

    if (response.statusCode == 401) {
      _handleUnauthorized();
      return;
    }

    if (response.statusCode == 403) {
      throw Exception('Administrator access required.');
    }

    final decoded = jsonDecode(response.body);

    if (response.statusCode != 200 ||
        decoded is! Map ||
        decoded['success'] != true) {
      throw Exception(
        decoded is Map
            ? decoded['detail']?.toString() ??
                'Unable to retrieve activity logs.'
            : 'Unable to retrieve activity logs.',
      );
    }

    final records = decoded['logs'];

    if (records is! List) {
      throw Exception('Invalid activity logs response.');
    }

    setState(() {
      totalActivityLogs =
          (decoded['total'] as num?)?.toInt() ?? 0;

      activityLogs = records
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    });
  } catch (e) {
    if (!mounted) return;

    setState(() {
      _activityLogsError =
          e.toString().replaceFirst('Exception: ', '');
    });
  } finally {
    if (mounted) {
      setState(() {
        _isLoadingActivityLogs = false;
      });
    }
  }
}
  // LOAD ADMIN ANALYSIS RECORDS

  Future<void> _loadAnalyses() async {
    if (!FryCountAuthService.isAuthenticated) return;

    setState(() {
      _isLoadingAnalyses = true;
      _analysesError = null;
    });

    try {
      final uri = Uri.parse('$baseUrl/api/admin/analyses').replace(
        queryParameters: const {
          'limit': '100',
          'offset': '0',
        },
      );

      final response = await http.get(
        uri,
        headers: FryCountAuthService.authHeaders,
      ).timeout(const Duration(seconds: 20));

      if (!mounted) return;

      if (response.statusCode == 401) {
        _handleUnauthorized();
        return;
      }

      if (response.statusCode == 403) {
        throw Exception('Administrator access required.');
      }

      final dynamic decoded = jsonDecode(response.body);

      if (response.statusCode != 200) {
        throw Exception(
          decoded is Map
              ? decoded['detail']?.toString() ??
                  'Unable to retrieve analysis records.'
              : 'Unable to retrieve analysis records.',
        );
      }

      dynamic records;

      if (decoded is List) {
        records = decoded;
      } else if (decoded is Map) {
        records = decoded['analyses'] ??
            decoded['records'] ??
            decoded['items'] ??
            decoded['data'];
      }

      if (records is! List) {
        throw Exception(
          'The analysis response does not contain a records list.',
        );
      }

      final loadedAnalyses = records
          .whereType<Map>()
          .map((record) => Map<String, dynamic>.from(record))
          .toList();

      if (!mounted) return;

      setState(() {
        analyses = loadedAnalyses;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _analysesError =
            e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingAnalyses = false;
        });
      }
    }
  }

  // ACTIVATE / DEACTIVATE USER ACCOUNT

  Future<void> _updateUserStatus(Map<String, dynamic> user) async {
    final userId = int.tryParse(user['id']?.toString() ?? '');
    if (userId == null) {
      _showMessage('Error', 'Invalid user ID.');
      return;
    }

    final currentStatus = user['is_active'] == true;
    final newStatus = !currentStatus;
    final userName = (user['full_name'] ?? 'this user').toString();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(newStatus ? 'Activate Account' : 'Deactivate Account'),
        content: Text(
          newStatus
              ? 'Are you sure you want to activate $userName?'
              : 'Are you sure you want to deactivate $userName? '
                  'This user will no longer be able to access FryCount.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(newStatus ? 'Activate' : 'Deactivate'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _updatingUserIds.add(userId));

    try {
      final response = await http.put(
        Uri.parse('$baseUrl/api/admin/users/$userId/status'),
        headers: {
          ...FryCountAuthService.authHeaders,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'is_active': newStatus}),
      ).timeout(const Duration(seconds: 20));

      if (!mounted) return;

      final dynamic decoded = jsonDecode(response.body);

      if (response.statusCode == 401) {
        _handleUnauthorized();
        return;
      }

      if (response.statusCode == 403) {
        throw Exception('Administrator access required.');
      }

      if (response.statusCode != 200 ||
          decoded is! Map<String, dynamic> ||
          decoded['success'] != true) {
        throw Exception(
          decoded is Map
              ? decoded['detail']?.toString() ??
                  'Unable to update user account.'
              : 'Unable to update user account.',
        );
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            newStatus
                ? '$userName has been activated.'
                : '$userName has been deactivated.',
          ),
          backgroundColor:
              newStatus ? Colors.green.shade700 : Colors.orange.shade800,
        ),
      );

      await _loadUsers();
      await _loadStatistics();
    } catch (e) {
      if (!mounted) return;
      _showMessage(
        'Update Failed',
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() => _updatingUserIds.remove(userId));
      }
    }
  }

  void _handleUnauthorized() {
    FryCountAuthService.logout();

    Navigator.pushNamedAndRemoveUntil(
      context,
      '/login',
      (route) => false,
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();

    _searchDebounce = Timer(
      const Duration(milliseconds: 500),
      () {
        if (mounted && selectedIndex == 1) {
          _loadUsers();
        }
      },
    );
  }

  void _showMessage(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }


  // MAIN BUILD METHOD

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Row(
          children: [
            Icon(Icons.water, color: accentColor),
            SizedBox(width: 10),
            Text(
              'FryCount',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(width: 8),
            Text(
              'ADMIN',
              style: TextStyle(
                fontSize: 11,
                color: accentColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () async {
  if (selectedIndex == 1) {
    await _loadUsers();
  } else if (selectedIndex == 3) {
    await _loadActivityLogs();
  } else {
    await _loadStatistics();
  }
},
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Notifications',
            onPressed: () {
              _showMessage(
                'Notifications',
                'No new notifications available.',
              );
            },
            icon: const Icon(Icons.notifications_none),
          ),
          const SizedBox(width: 8),
          const Padding(
            padding: EdgeInsets.only(right: 16),
            child: CircleAvatar(
              backgroundColor: accentColor,
              child: Icon(
                Icons.person,
                color: backgroundColor,
              ),
            ),
          ),
        ],
      ),
      body: _isCheckingAccess
          ? const Center(
              child: CircularProgressIndicator(
                color: accentColor,
              ),
            )
          : Row(
              children: [
                _buildSidebar(),
                Expanded(
                  child: Container(
                    color: const Color(0xFF082F34),
                    child: _buildSelectedPage(),
                  ),
                ),
              ],
            ),
    );
  }

  // SIDEBAR

  Widget _buildSidebar() {
    return Container(
      width: 230,
      color: cardColor,
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            child: Text(
              'ADMIN MENU',
              style: TextStyle(
                color: mutedColor,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ),
          ...List.generate(menuItems.length, (index) {
            final isSelected = selectedIndex == index;

            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                selected: isSelected,
                selectedTileColor:
                    accentColor.withValues(alpha: 0.15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                leading: Icon(
                  menuIcons[index],
                  color: isSelected ? accentColor : mutedColor,
                ),
                title: Text(
                  menuItems[index],
                  style: TextStyle(
                    color: isSelected
                        ? accentColor
                        : Colors.white,
                    fontSize: 13,
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
                onTap: () {
                  setState(() {
                    selectedIndex = index;
                  });

                 if (index == 1) {
  _loadUsers();
} else if (index == 3) {
  _loadActivityLogs();
}
                },
              ),
            );
          }),
          const Spacer(),
          const Divider(color: Colors.white24),
          ListTile(
            leading: const Icon(
              Icons.logout,
              color: Colors.redAccent,
            ),
            title: const Text(
              'Logout',
              style: TextStyle(color: Colors.redAccent),
            ),
            onTap: _confirmLogout,
          ),
        ],
      ),
    );
  }

  // PAGE ROUTING

  Widget _buildSelectedPage() {
    switch (selectedIndex) {
      case 1:
        return _buildUserManagement();

      case 2:
  return _buildAnalysisMonitoring();

      case 3:
  return _buildActivityLogs();

      case 4:
  return _buildSystemSettingsPage();

      default:
        return _buildDashboard();
    }
  }

  // ADMIN DASHBOARD

  Widget _buildDashboard() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Admin Dashboard',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Welcome to the FryCount administration panel.',
                      style: TextStyle(color: mutedColor),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _isLoadingStatistics
                    ? null
                    : _loadStatistics,
                icon: const Icon(
                  Icons.refresh,
                  color: accentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          if (_isLoadingStatistics)
            const LinearProgressIndicator(
              color: accentColor,
              backgroundColor: cardColor,
            ),
          if (_statisticsError != null)
            _buildErrorBanner(
              _statisticsError!,
              _loadStatistics,
            ),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns =
                  constraints.maxWidth >= 850
                      ? 4
                      : constraints.maxWidth >= 500
                          ? 2
                          : 1;

              return GridView.count(
                crossAxisCount: columns,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                childAspectRatio:
                    columns == 1 ? 3.0 : 1.5,
                shrinkWrap: true,
                physics:
                    const NeverScrollableScrollPhysics(),
                children: [
                  _StatCard(
                    title: 'Total Users',
                    value: totalUsers.toString(),
                    icon: Icons.people_outline,
                    note: '$activeUsers active users',
                  ),
                  _StatCard(
                    title: 'Total Analyses',
                    value: totalAnalyses.toString(),
                    icon: Icons.analytics_outlined,
                    note:
                        '$totalDetectedMilkfish milkfish detected',
                  ),
                  _StatCard(
                    title: 'Registered Farmers',
                    value: totalFarmers.toString(),
                    icon: Icons.agriculture_outlined,
                    note: '$totalAdmins administrators',
                  ),
                  _StatCard(
                    title: 'System Status',
                    value: systemStatus,
                    icon: Icons.monitor_heart_outlined,
                    note: _statisticsError == null
                        ? 'Backend statistics available'
                        : 'Check backend connection',
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 28),
          const Text(
            'Administration Overview',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          _buildOverviewCard(
            Icons.people_outline,
            'User Management',
            'View and manage registered farmer and administrator accounts.',
            () {
              setState(() => selectedIndex = 1);
              _loadUsers();
            },
          ),
          _buildOverviewCard(
            Icons.analytics_outlined,
            'Analysis Monitoring',
            'Review milkfish fry image analysis records and results.',
            () => setState(() => selectedIndex = 2),
          ),
          _buildOverviewCard(
            Icons.history,
            'Activity Logs',
            'Review important activities performed in the system.',
            () => setState(() => selectedIndex = 3),
          ),
          _buildOverviewCard(
            Icons.settings_outlined,
            'System Settings',
            'View system administration settings.',
            () => setState(() => selectedIndex = 4),
          ),
        ],
      ),
    );
  }

  // USER MANAGEMENT PAGE

  Widget _buildUserManagement() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'User Management',
            style: TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'View and monitor registered FryCount accounts.',
            style: TextStyle(color: mutedColor),
          ),
          const SizedBox(height: 24),

          // USER COUNT CARD

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.people_outline,
                  color: accentColor,
                  size: 30,
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Registered Accounts',
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      '${users.length} users displayed',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Refresh users',
                  onPressed:
                      _isLoadingUsers ? null : _loadUsers,
                  icon: const Icon(
                    Icons.refresh,
                    color: accentColor,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // SEARCH FIELD

          TextField(
            controller: _userSearchController,
            onChanged: _onSearchChanged,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Search name, email, or phone number...',
              hintStyle: const TextStyle(color: mutedColor),
              prefixIcon: const Icon(
                Icons.search,
                color: mutedColor,
              ),
              filled: true,
              fillColor: cardColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),

          const SizedBox(height: 14),

          // FILTERS

          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 180,
                child: _buildFilterDropdown(
                  label: 'Role',
                  value: _selectedRole,
                  items: const [
                    'All',
                    'Farmer',
                    'Admin',
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedRole = value!;
                    });
                    _loadUsers();
                  },
                ),
              ),
              SizedBox(
                width: 180,
                child: _buildFilterDropdown(
                  label: 'Account Status',
                  value: _selectedStatus,
                  items: const [
                    'All',
                    'Active',
                    'Inactive',
                  ],
                  onChanged: (value) {
                    setState(() {
                      _selectedStatus = value!;
                    });
                    _loadUsers();
                  },
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          if (_isLoadingUsers)
            const LinearProgressIndicator(
              color: accentColor,
              backgroundColor: cardColor,
            ),

          if (_usersError != null)
            _buildErrorBanner(
              _usersError!,
              _loadUsers,
            ),

          const SizedBox(height: 12),

          // USER LIST

          if (!_isLoadingUsers &&
              _usersError == null &&
              users.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(35),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.people_outline,
                    color: mutedColor,
                    size: 48,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'No registered users found.',
                    style: TextStyle(color: mutedColor),
                  ),
                ],
              ),
            ),

          if (users.isNotEmpty)
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Text(
                          'REGISTERED USERS',
                          style: TextStyle(
                            color: accentColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(
                    color: Colors.white12,
                    height: 1,
                  ),
                  ...users.map(_buildUserCard),
                ],
              ),
            ),

          const SizedBox(height: 20),

          Text(
            'Showing ${users.length} account(s). Maximum 100 records per request.',
            style: const TextStyle(
              color: mutedColor,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }


  // ANALYSIS MONITORING PAGE

  Widget _buildAnalysisMonitoring() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Analysis Monitoring',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'View and monitor milkfish fry image analysis records.',
                      style: TextStyle(color: mutedColor),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh analyses',
                onPressed: _isLoadingAnalyses ? null : _loadAnalyses,
                icon: const Icon(
                  Icons.refresh,
                  color: accentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.analytics_outlined,
                  color: accentColor,
                  size: 30,
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Analysis Records',
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      '${analyses.length} records displayed',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          if (_isLoadingAnalyses)
            const LinearProgressIndicator(
              color: accentColor,
              backgroundColor: cardColor,
            ),

          if (_analysesError != null)
            _buildErrorBanner(
              _analysesError!,
              _loadAnalyses,
            ),

          const SizedBox(height: 12),

          if (!_isLoadingAnalyses &&
              _analysesError == null &&
              analyses.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(35),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.image_search_outlined,
                    color: mutedColor,
                    size: 48,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'No analysis records found.',
                    style: TextStyle(color: mutedColor),
                  ),
                ],
              ),
            ),

          if (analyses.isNotEmpty)
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Text(
                          'MILKFISH FRY ANALYSIS RECORDS',
                          style: TextStyle(
                            color: accentColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(
                    color: Colors.white12,
                    height: 1,
                  ),
                  ...analyses.map(_buildAnalysisCard),
                ],
              ),
            ),

          const SizedBox(height: 20),

          Text(
            'Showing ${analyses.length} analysis record(s). '
            'Maximum 100 records per request.',
            style: const TextStyle(
              color: mutedColor,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  // INDIVIDUAL ANALYSIS RECORD CARD

  Widget _buildAnalysisCard(Map<String, dynamic> analysis) {
    final id = analysis['id']?.toString() ?? '-';
    final userName =
        analysis['user_name']?.toString() ?? 'Unknown User';
    final email =
        analysis['user_email']?.toString() ?? 'No email';
    final filename =
        analysis['original_filename']?.toString() ?? 'Unknown file';
    final count =
        analysis['milkfish_count']?.toString() ?? '0';
    final width =
        analysis['image_width']?.toString() ?? '-';
    final height =
        analysis['image_height']?.toString() ?? '-';
    final model =
        analysis['model_name']?.toString() ?? 'Unknown model';
    final confidence =
        analysis['confidence_threshold']?.toString() ?? '-';

    final densityMethod =
    analysis['density_method']?.toString();

final measurementValue =
    analysis['measurement_value']?.toString();

final estimatedDensity =
    analysis['estimated_density']?.toString();
    final createdAt =
        analysis['created_at']?.toString() ?? '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.white12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFF075B57),
                child: Icon(
                  Icons.analytics_outlined,
                  color: accentColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email,
                      style: const TextStyle(
                        color: mutedColor,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              _buildStatusBadge(
                'RECORD #$id',
                accentColor,
              ),
            ],
          ),

          const SizedBox(height: 14),

          _buildUserDetail(
            Icons.image_outlined,
            'File: $filename',
          ),

          const SizedBox(height: 8),

          _buildUserDetail(
            Icons.water_drop_outlined,
            'Milkfish detected: $count',
          ),

          const SizedBox(height: 8),

_buildUserDetail(
  Icons.science_outlined,
  'Density method: ${densityMethod ?? "Not provided"}',
),

const SizedBox(height: 8),

_buildUserDetail(
  Icons.straighten,
  'Measurement value: ${measurementValue ?? "Not provided"}',
),

const SizedBox(height: 8),

_buildUserDetail(
  Icons.water_outlined,
  'Estimated density: ${estimatedDensity ?? "Not available"}',
),

          const SizedBox(height: 8),

          _buildUserDetail(
            Icons.photo_size_select_large_outlined,
            'Image dimensions: $width x $height',
          ),

          const SizedBox(height: 8),

          _buildUserDetail(
            Icons.memory_outlined,
            'Model: $model',
          ),

          const SizedBox(height: 8),

          _buildUserDetail(
            Icons.tune,
            'Confidence threshold: $confidence',
          ),

          if (createdAt.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildUserDetail(
              Icons.calendar_today_outlined,
              'Analyzed: ${_formatDate(createdAt)}',
            ),
          ],
        ],
      ),
    );
  }

  // FILTER DROPDOWN

  Widget _buildFilterDropdown({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: mutedColor,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 7),
        DropdownButtonFormField<String>(
          initialValue: value,
          dropdownColor: cardColor,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            filled: true,
            fillColor: cardColor,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide.none,
            ),
          ),
          items: items.map((item) {
            return DropdownMenuItem<String>(
              value: item,
              child: Text(item),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ],
    );
  }


  // USER CARD

  Widget _buildUserCard(Map<String, dynamic> user) {
    final name =
        (user['full_name'] ?? 'Unknown User').toString();

    final email =
        (user['email'] ?? 'No email').toString();

    final phone =
        (user['phone_number'] ?? 'No phone number').toString();

    final role =
        (user['role'] ?? 'farmer').toString();

    final isActive = user['is_active'] == true;
    final isVerified = user['email_verified'] == true;

    final createdAt = user['created_at']?.toString() ?? '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.white12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor:
                    accentColor.withValues(alpha: 0.15),
                child: Text(
                  name.isNotEmpty
                      ? name[0].toUpperCase()
                      : '?',
                  style: const TextStyle(
                    color: accentColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email,
                      style: const TextStyle(
                        color: mutedColor,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              _buildStatusBadge(
                role.toUpperCase(),
                role.toLowerCase() == 'admin'
                    ? Colors.orange
                    : accentColor,
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildUserDetail(
            Icons.phone_outlined,
            phone,
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Icon(
                isActive
                    ? Icons.check_circle_outline
                    : Icons.block,
                color: isActive
                    ? accentColor
                    : Colors.redAccent,
                size: 16,
              ),
              const SizedBox(width: 7),
              Text(
                isActive ? 'Active' : 'Inactive',
                style: TextStyle(
                  color: isActive
                      ? accentColor
                      : Colors.redAccent,
                  fontSize: 11,
                ),
              ),
              const SizedBox(width: 18),
              Icon(
                isVerified
                    ? Icons.verified_outlined
                    : Icons.mark_email_unread_outlined,
                color: isVerified
                    ? accentColor
                    : Colors.orangeAccent,
                size: 16,
              ),
              const SizedBox(width: 7),
              Text(
                isVerified
                    ? 'Email Verified'
                    : 'Email Not Verified',
                style: TextStyle(
                  color: isVerified
                      ? accentColor
                      : Colors.orangeAccent,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          if (createdAt.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildUserDetail(
              Icons.calendar_today_outlined,
              'Registered: ${_formatDate(createdAt)}',
            ),
          ],
          const SizedBox(height: 5),
          Text(
            'User ID: ${user['id'] ?? '-'}',
            style: const TextStyle(
              color: mutedColor,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: _updatingUserIds.contains(
                int.tryParse(user['id']?.toString() ?? ''),
              )
                  ? null
                  : () => _updateUserStatus(user),
              icon: _updatingUserIds.contains(
                int.tryParse(user['id']?.toString() ?? ''),
              )
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: accentColor,
                      ),
                    )
                  : Icon(
                      isActive
                          ? Icons.block
                          : Icons.check_circle_outline,
                      size: 17,
                    ),
              label: Text(
                _updatingUserIds.contains(
                  int.tryParse(user['id']?.toString() ?? ''),
                )
                    ? 'Updating...'
                    : isActive
                        ? 'Deactivate Account'
                        : 'Activate Account',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor:
                    isActive ? Colors.redAccent : accentColor,
                side: BorderSide(
                  color: isActive ? Colors.redAccent : accentColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserDetail(IconData icon, String value) {
    return Row(
      children: [
        Icon(
          icon,
          color: mutedColor,
          size: 16,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: mutedColor,
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  String _formatDate(String value) {
    try {
      final date = DateTime.parse(value).toLocal();

      return '${date.month}/${date.day}/${date.year}';
    } catch (_) {
      return value;
    }
  }

  // ERROR MESSAGE

  Widget _buildErrorBanner(
    String message,
    VoidCallback onRetry,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Colors.redAccent.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline,
            color: Colors.redAccent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text(
              'Retry',
              style: TextStyle(color: accentColor),
            ),
          ),
        ],
      ),
    );
  }

  // OVERVIEW CARD

  Widget _buildOverviewCard(
    IconData icon,
    String title,
    String description,
    VoidCallback onTap,
  ) {
    return Card(
      color: cardColor,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 10,
        ),
        leading: Icon(
          icon,
          color: accentColor,
          size: 28,
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            description,
            style: const TextStyle(
              color: mutedColor,
              fontSize: 12,
            ),
          ),
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios,
          color: mutedColor,
          size: 15,
        ),
        onTap: onTap,
      ),
    );
  }
Widget _buildActivityLogs() {
  return SingleChildScrollView(
    padding: const EdgeInsets.all(28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Activity Logs',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 27,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Review system activities and account actions.',
                    style: TextStyle(color: mutedColor),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: _isLoadingActivityLogs
                  ? null
                  : _loadActivityLogs,
              icon: const Icon(
                Icons.refresh,
                color: accentColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.history,
                color: accentColor,
                size: 30,
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Recorded Activities',
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    '$totalActivityLogs activities recorded',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        if (_isLoadingActivityLogs)
          const LinearProgressIndicator(
            color: accentColor,
          ),

        if (_activityLogsError != null)
          _buildErrorBanner(
            _activityLogsError!,
            _loadActivityLogs,
          ),

        if (!_isLoadingActivityLogs &&
            _activityLogsError == null &&
            activityLogs.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(40),
              child: Text(
                'No activity records found.',
                style: TextStyle(color: mutedColor),
              ),
            ),
          ),

        if (activityLogs.isNotEmpty)
          Container(
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'RECENT SYSTEM ACTIVITIES',
                      style: TextStyle(
                        color: accentColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                const Divider(
                  color: Colors.white12,
                  height: 1,
                ),
                ...activityLogs.map((log) {
                  final action =
                      '${log['action'] ?? 'ACTIVITY'}';
                  final name =
                      '${log['user_name'] ?? 'Unknown User'}';
                  final email =
                      '${log['user_email'] ?? 'No email'}';
                  final description =
                      '${log['description'] ?? 'No description'}';
                  final ip =
                      '${log['ip_address'] ?? 'Not recorded'}';
                  final date =
                      '${log['created_at'] ?? ''}';

                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: Colors.white12,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const CircleAvatar(
                              backgroundColor: Color(0x3300C99A),
                              child: Icon(
                                Icons.history,
                                color: accentColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    email,
                                    style: const TextStyle(
                                      color: mutedColor,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _buildStatusBadge(
                              action,
                              accentColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _buildUserDetail(
                          Icons.description_outlined,
                          description,
                        ),
                        const SizedBox(height: 8),
                        _buildUserDetail(
                          Icons.language,
                          'IP Address: $ip',
                        ),
                        const SizedBox(height: 8),
                        _buildUserDetail(
                          Icons.calendar_today_outlined,
                          'Date: ${_formatDate(date)}',
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Activity ID: ${log['id'] ?? '-'}'
                          ' | User ID: ${log['user_id'] ?? '-'}',
                          style: const TextStyle(
                            color: mutedColor,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),

        const SizedBox(height: 16),

        Text(
          'Showing ${activityLogs.length} of '
          '$totalActivityLogs activities.',
          style: const TextStyle(
            color: mutedColor,
            fontSize: 11,
          ),
        ),
      ],
    ),
  );
}
  // PLACEHOLDER PAGES

  
Widget _buildSystemSettingsPage() {
  if (_isLoadingSystemSettings) {
    return const Center(
      child: CircularProgressIndicator(
        color: accentColor,
      ),
    );
  }

  return SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 750),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'System Settings',
              style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Manage FryCount system configuration and preferences.',
              style: TextStyle(color: mutedColor),
            ),
            const SizedBox(height: 24),

            TextField(
              controller: TextEditingController(text: _systemName),
              style: const TextStyle(color: Colors.white),
              onChanged: (value) => _systemName = value,
              decoration: const InputDecoration(
                labelText: 'System Name',
                labelStyle: TextStyle(color: mutedColor),
                enabledBorder: OutlineInputBorder(),
                focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: accentColor),
                ),
              ),
            ),
            const SizedBox(height: 18),

            SwitchListTile(
              value: _allowRegistration,
              onChanged: (value) {
                setState(() => _allowRegistration = value);
              },
              title: const Text(
                'Allow Registration',
                style: TextStyle(color: Colors.white),
              ),
              activeThumbColor: accentColor,
            ),

            const SizedBox(height: 12),
            const Text(
              'Confidence Threshold',
              style: TextStyle(color: Colors.white),
            ),
            Slider(
              value: _confidenceThreshold.clamp(0.001, 1.0),
              min: 0.001,
              max: 1.0,
              divisions: 999,
              activeColor: accentColor,
              label: _confidenceThreshold.toStringAsFixed(3),
              onChanged: (value) {
                setState(() => _confidenceThreshold = value);
              },
            ),
            Text(
              _confidenceThreshold.toStringAsFixed(3),
              style: const TextStyle(color: mutedColor),
            ),

            const SizedBox(height: 12),
            SwitchListTile(
              value: _notificationsEnabled,
              onChanged: (value) {
                setState(() => _notificationsEnabled = value);
              },
              title: const Text(
                'Notifications Enabled',
                style: TextStyle(color: Colors.white),
              ),
              activeThumbColor: accentColor,
            ),

            if (_systemSettingsError != null) ...[
              const SizedBox(height: 12),
              Text(
                _systemSettingsError!,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ],

            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _isSavingSystemSettings
                  ? null
                  : _saveSystemSettings,
              icon: _isSavingSystemSettings
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.save),
              label: Text(
                _isSavingSystemSettings
                    ? 'Saving...'
                    : 'Save Settings',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                foregroundColor: backgroundColor,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}


  // LOGOUT CONFIRMATION

  void _confirmLogout() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm Logout'),
        content: const Text(
          'Are you sure you want to log out?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);

              FryCountAuthService.logout();

              Navigator.pushNamedAndRemoveUntil(
                context,
                '/login',
                (route) => false,
              );
            },
            child: const Text(
              'Logout',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }
}

// ADMIN STATISTICS CARD

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final String note;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.note,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: const Color(0xFF0B494C),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: const Color(0xFF00C99A),
                size: 21,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFFB5CDCB),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            note,
            style: const TextStyle(
              color: Color(0xFF9BB9B8),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}
