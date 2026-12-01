import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../services/auth_service.dart';
import 'identify_screen.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

const Color dashTeal = Color(0xFF243F4D);
const Color dashBlue = Color(0xFF61C8EF);
const Color dashBg = Color(0xFFF7F9FB);
const Color dashText = Color(0xFF24313A);
const Color dashMuted = Color(0xFF89949D);

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}


class _DashboardScreenState extends State<DashboardScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey =
      GlobalKey<ScaffoldState>();

  int selectedMenu = 0;
  String searchText = '';
  String userName = 'Registered User';

  final TextEditingController _searchController =
    TextEditingController();

final FocusNode _searchFocusNode = FocusNode();

  Uint8List? selectedImageBytes;
  String? selectedFileName;

  static const String baseUrl = 'http://127.0.0.1:8000';

  int imagesUploaded = 0;
  int completedAnalyses = 0;
  int pendingAnalyses = 0;
  bool isLoadingDashboard = false;
  bool isLoadingHistory = false;
  String? dashboardError;
  String? historyError;
  List<Map<String, dynamic>> recentAnalyses = [];
  List<Map<String, dynamic>> analysisHistory = [];


  final List<String> menuItems = [
    'Dashboard',
    'Image Analysis',
    'Analysis History',
    'Reports',
    'Settings',
  ];

  final List<IconData> menuIcons = [
    Icons.dashboard_outlined,
    Icons.image_search_outlined,
    Icons.history_rounded,
    Icons.description_outlined,
    Icons.settings_outlined,
  ];

  @override
  void initState() {
    super.initState();
    final account = FryCountAuthService.currentAccount;
    if (account != null && account.fullName.trim().isNotEmpty) {
      userName = account.fullName;
    }
    _loadDashboardData();
    _loadAnalysisHistory();
  }
  @override
void dispose() {
  _searchController.dispose();
  _searchFocusNode.dispose();
  super.dispose();
}

  Future<void> _loadDashboardData() async {
    if (!FryCountAuthService.isAuthenticated) {
      if (mounted) setState(() => dashboardError = 'Please log in again.');
      return;
    }

    if (mounted) {
      setState(() {
        isLoadingDashboard = true;
        dashboardError = null;
      });
    }

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/user/dashboard'),
        headers: FryCountAuthService.authHeaders,
      ).timeout(const Duration(seconds: 20));

      if (!mounted) return;
      if (response.statusCode == 401) {
        _handleUnauthorized();
        return;
      }

      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode != 200 ||
          decoded is! Map<String, dynamic> ||
          decoded['success'] != true) {
        throw Exception(decoded is Map
            ? decoded['detail']?.toString() ?? 'Unable to load dashboard.'
            : 'Invalid dashboard response.');
      }

      final stats = decoded['statistics'];
      final recent = decoded['recent_analyses'];
      if (stats is! Map || recent is! List) {
        throw Exception('Dashboard response has an invalid format.');
      }

      setState(() {
        imagesUploaded = (stats['images_uploaded'] as num?)?.toInt() ?? 0;
        completedAnalyses = (stats['completed_analyses'] as num?)?.toInt() ?? 0;
        pendingAnalyses = (stats['pending_analyses'] as num?)?.toInt() ?? 0;
        recentAnalyses = recent
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => dashboardError = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => isLoadingDashboard = false);
    }
  }

  Future<void> _loadAnalysisHistory() async {
    if (!FryCountAuthService.isAuthenticated) return;

    if (mounted) {
      setState(() {
        isLoadingHistory = true;
        historyError = null;
      });
    }

    try {
      final uri = Uri.parse('$baseUrl/api/user/analysis-history').replace(
        queryParameters: const {'limit': '100', 'offset': '0'},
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

      final dynamic decoded = jsonDecode(response.body);
      if (response.statusCode != 200 ||
          decoded is! Map<String, dynamic> ||
          decoded['success'] != true ||
          decoded['analyses'] is! List) {
        throw Exception(decoded is Map
            ? decoded['detail']?.toString() ?? 'Unable to load analysis history.'
            : 'Invalid analysis history response.');
      }

      setState(() {
        analysisHistory = (decoded['analyses'] as List)
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => historyError = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => isLoadingHistory = false);
    }
  }

  // Total fry detected across the records currently loaded from the API.
  int get totalDetectedMilkfish => analysisHistory.fold<int>(
        0,
        (sum, record) =>
            sum + ((record['milkfish_count'] as num?)?.toInt() ?? 0),
      );

  List<MapEntry<String, int>> _dailyAnalysisTotals() {
    final totals = <String, int>{};
    for (final record in analysisHistory) {
      final rawDate = (record['created_at'] ?? '').toString();
      final parsed = DateTime.tryParse(rawDate)?.toLocal();
      if (parsed == null) continue;
      final key = '${parsed.year.toString().padLeft(4, '0')}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
      totals[key] = (totals[key] ?? 0) + 1;
    }
    final entries = totals.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    if (entries.length > 7) {
      return entries.sublist(entries.length - 7);
    }
    return entries;
  }

  Widget _analysisTrendChart() {
    final days = _dailyAnalysisTotals();
    if (days.isEmpty) {
      return const Text(
        'No dated analysis records available yet.',
        style: TextStyle(color: dashMuted),
      );
    }
    final maxValue = days.map((e) => e.value).reduce((a, b) => a > b ? a : b);
    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: days.map((entry) {
          final fraction = maxValue == 0 ? 0.0 : entry.value / maxValue;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('${entry.value}', style: const TextStyle(fontSize: 11, color: dashText, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: fraction.clamp(0.05, 1.0),
                        widthFactor: 0.65,
                        child: Container(
                          decoration: BoxDecoration(
                            color: dashBlue,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(entry.key.substring(5), style: const TextStyle(fontSize: 10, color: dashMuted)),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

Widget _reportsAnalysisTrendChart() {
  final days = _dailyAnalysisTotals();

  if (days.isEmpty) {
    return const Padding(
      padding: EdgeInsets.all(20),
      child: Center(
        child: Text(
          'No analysis records available for the selected period.',
          style: TextStyle(color: dashMuted),
        ),
      ),
    );
  }

  final total = days.fold<int>(
    0,
    (sum, entry) => sum + entry.value,
  );

  final maxValue = days
      .map((entry) => entry.value)
      .reduce((a, b) => a > b ? a : b);

  const months = [
    'January', 'February', 'March', 'April',
    'May', 'June', 'July', 'August',
    'September', 'October', 'November', 'December',
  ];

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'A total of $total completed analyses across ${days.length} active days.',
        style: const TextStyle(
          color: dashText,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 8),
      const Text(
        'Each bar shows how many fry-counting analyses were completed on a particular day.',
        style: TextStyle(
          color: dashMuted,
          fontSize: 12,
          height: 1.5,
        ),
      ),
      const SizedBox(height: 22),
      ...days.map((entry) {
        final date = DateTime.tryParse(entry.key);
        final label = date == null
            ? entry.key
            : '${months[date.month - 1]} ${date.day}, ${date.year}';

        final percentage = entry.value / maxValue;

        return Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: dashText,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '${entry.value} ${entry.value == 1 ? 'analysis' : 'analyses'}',
                    style: const TextStyle(
                      color: dashText,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: percentage,
                  minHeight: 18,
                  backgroundColor: dashBlue.withValues(alpha: 0.12),
                  valueColor: const AlwaysStoppedAnimation<Color>(dashBlue),
                ),
              ),
            ],
          ),
        );
      }),
      const SizedBox(height: 4),
      const Text(
        'Higher bars indicate more completed analyses on that date.',
        style: TextStyle(
          color: dashMuted,
          fontSize: 11,
        ),
      ),
    ],
  );
}


  void _handleUnauthorized() {
    FryCountAuthService.logout();
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

Widget _dashboardAnalysisTrendChart() {
  final days = _dailyAnalysisTotals();

  if (days.isEmpty) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: Text(
          'No analysis activity recorded yet.',
          style: TextStyle(color: dashMuted),
        ),
      ),
    );
  }

  final totalAnalyses = days.fold<int>(
    0,
    (sum, entry) => sum + entry.value,
  );

  final maxValue = days
      .map((entry) => entry.value)
      .reduce((a, b) => a > b ? a : b);

  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: _trendSummaryItem(
              'Analyses shown',
              '$totalAnalyses',
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _trendSummaryItem(
              'Active days',
              '${days.length}',
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      const Text(
        'Daily analysis activity',
        style: TextStyle(
          color: dashText,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 6),
      const Text(
        'Each bar represents the number of completed analyses on that date.',
        style: TextStyle(
          color: dashMuted,
          fontSize: 11,
        ),
      ),
      const SizedBox(height: 16),
      SizedBox(
        height: 170,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: days.map((entry) {
            final fraction = entry.value / maxValue;
            final parsedDate = DateTime.tryParse(entry.key);
            final dateLabel = parsedDate == null
                ? entry.key
                : '${months[parsedDate.month - 1]} ${parsedDate.day}';

            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '${entry.value}',
                      style: const TextStyle(
                        color: dashText,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: fraction.clamp(0.05, 1.0),
                          widthFactor: 0.65,
                          child: Container(
                            decoration: BoxDecoration(
                              color: dashBlue,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      dateLabel,
                      style: const TextStyle(
                        color: dashMuted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
      const SizedBox(height: 12),
      Text(
        'You completed $totalAnalyses analyses across ${days.length} active days in the dates shown.',
        style: const TextStyle(
          color: dashMuted,
          fontSize: 11,
          height: 1.5,
        ),
      ),
    ],
  );
}

Widget _trendSummaryItem(String label, String value) {
  return Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: dashBlue.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: dashMuted,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: const TextStyle(
            color: dashText,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  );
}


  Future<void> _refreshDashboard() async {
    await Future.wait([_loadDashboardData(), _loadAnalysisHistory()]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final args = ModalRoute.of(context)?.settings.arguments;

    if (args is String && args.trim().isNotEmpty) {
      userName = args.trim();
    }
  }

  String _monthName(int month) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    return months[month - 1];
  }

  


Future<void> _pickImage() async {
  try {
    final result = await FilePicker.pickFiles(
      type: FileType.image,
    );

    if (result.isEmpty) return;

    final file = result.first;
    final bytes = await file.readAsBytes();

    if (bytes.isEmpty) {
      if (!mounted) return;
      _showMessage('Upload failed', 'Unable to read image.');
      return;
    }

    final extension = file.name.toLowerCase().split('.').last;

    if (!['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
      if (!mounted) return;
      _showMessage(
        'Invalid image',
        'Only JPG, JPEG, PNG, and WEBP are allowed.',
      );
      return;
    }

    if (!mounted) return;

    setState(() {
      selectedImageBytes = bytes;
      selectedFileName = file.name;
    });
  } catch (e) {
    if (!mounted) return;
    _showMessage('Upload error', '$e');
  }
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



List<String> _getGlobalSearchOptions(String query) {
  if (query.trim().isEmpty) return [];

  final options = <String>[
    ...menuItems,
    ...analysisHistory.map(
      (record) => (record['original_filename'] ?? '').toString(),
    ),
  ];

  return options
      .where((item) => item.toLowerCase().contains(query.toLowerCase()))
      .toSet()
      .toList();
}

void _handleGlobalSearchSelection(String selection) {
  final pageIndex = menuItems.indexWhere(
    (item) => item.toLowerCase() == selection.toLowerCase(),
  );

  if (pageIndex >= 0) {
    _searchController.clear();
    _selectMenu(pageIndex);
    return;
  }

  setState(() {
    selectedMenu = 2;
    searchText = selection;
  });

  _searchController.clear();
  _loadAnalysisHistory();
}


  void _selectMenu(int index) {
    setState(() {
      selectedMenu = index;
      searchText = '';
    });
    if (index == 0) _loadDashboardData();
    if (index == 2) _loadAnalysisHistory();

    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final mobile = constraints.maxWidth < 750;

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: dashBg,
          drawer: mobile
              ? Drawer(
                  backgroundColor: dashTeal,
                  child: SafeArea(
                    child: _sidebar(),
                  ),
                )
              : null,
          body: Row(
            children: [
              if (!mobile)
                SizedBox(
                  width: 230,
                  child: _sidebar(),
                ),
              Expanded(
                child: Column(
                  children: [
                    _topBar(mobile),
                    Expanded(
                      child: _page(mobile),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sidebar() {
    return Container(
      color: dashTeal,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(22, 25, 12, 30),
              child: Row(
                children: [
                  Icon(
                    Icons.set_meal_rounded,
                    color: dashBlue,
                    size: 33,
                  ),
                  SizedBox(width: 9),
                  Text(
                    'FryCount',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'MAIN MENU',
                style: TextStyle(
                  color: Color(0x99FFFFFF),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 12),
            ...List.generate(menuItems.length, (index) {
              final active = selectedMenu == index;

              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                  selected: active,
                  selectedTileColor: dashBlue,
                  leading: Icon(
                    menuIcons[index],
                    color: active
                        ? dashTeal
                        : const Color(0xFFB5C7D0),
                  ),
                  title: Text(
                    menuItems[index],
                    style: TextStyle(
                      color: active
                          ? dashTeal
                          : const Color(0xFFB5C7D0),
                      fontWeight: active
                          ? FontWeight.bold
                          : FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                  onTap: () => _selectMenu(index),
                ),
              );
            }),
            const Spacer(),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Smart Aquaculture\n'
                'Smarter monitoring. Healthier aquaculture.',
                style: TextStyle(
                  color: Color(0xFFB5C7D0),
                  height: 1.6,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  
Widget _topBar(bool mobile) {
  return Container(
    height: 74,
    padding: EdgeInsets.symmetric(
      horizontal: mobile ? 10 : 26,
    ),
    color: Colors.white,
    child: Row(
      children: [
        if (mobile)
          IconButton(
            onPressed: () {
              _scaffoldKey.currentState?.openDrawer();
            },
            icon: const Icon(Icons.menu),
          ),
        Expanded(
          child: Container(
            height: 42,
            constraints: const BoxConstraints(maxWidth: 380),
            decoration: BoxDecoration(
              color: dashBg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: const Color(0xFFE9EDF0),
              ),
            ),
            child: RawAutocomplete<String>(
              textEditingController: _searchController,
              focusNode: _searchFocusNode,
              optionsBuilder: (value) {
                return _getGlobalSearchOptions(value.text);
              },
              onSelected: _handleGlobalSearchSelection,
              fieldViewBuilder: (
                context,
                controller,
                focusNode,
                onFieldSubmitted,
              ) {
                return TextField(
                  controller: controller,
                  focusNode: focusNode,
                  onChanged: (value) {
                    setState(() {
                      searchText = value;
                    });
                  },
                  decoration: const InputDecoration(
                    hintText: 'Search pages or analysis records...',
                    prefixIcon: Icon(
                      Icons.search,
                      color: dashMuted,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                      vertical: 11,
                    ),
                  ),
                );
              },
              optionsViewBuilder: (
                context,
                onSelected,
                options,
              ) {
                final results = options.toList();

                return Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    elevation: 5,
                    borderRadius: BorderRadius.circular(10),
                    color: Colors.white,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 380,
                        maxHeight: 260,
                      ),
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                        ),
                        shrinkWrap: true,
                        itemCount: results.length,
                        itemBuilder: (context, index) {
                          final result = results[index];

                          final isPage = menuItems.any(
                            (item) =>
                                item.toLowerCase() ==
                                result.toLowerCase(),
                          );

                          return ListTile(
                            dense: true,
                            leading: Icon(
                              isPage
                                  ? Icons.dashboard_outlined
                                  : Icons.image_outlined,
                              color: dashTeal,
                              size: 20,
                            ),
                            title: Text(
                              result,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: dashText,
                                fontSize: 13,
                              ),
                            ),
                            subtitle: Text(
                              isPage
                                  ? 'System page'
                                  : 'Analysis record',
                              style: const TextStyle(
                                color: dashMuted,
                                fontSize: 11,
                              ),
                            ),
                            onTap: () => onSelected(result),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(width: 10),
        CircleAvatar(
          backgroundColor: const Color(0xFFDCEEF5),
          child: Text(
            userName.isNotEmpty
                ? userName[0].toUpperCase()
                : 'U',
            style: const TextStyle(
              color: dashTeal,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (!mobile) ...[
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              userName,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: dashText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    ),
  );
}


  Widget _page(bool mobile) {
    switch (selectedMenu) {
      case 1:
        return _imageAnalysisPage(mobile);
      case 2:
        return _historyPage(mobile);
      case 3:
        return _reportsPage(mobile);
      case 4:
        return _settingsPage(mobile);
      default:
        return _dashboard(mobile);
    }
  }

  Widget _wrapPage(
    String title,
    String subtitle,
    bool mobile,
    List<Widget> children,
  ) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(mobile ? 16 : 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: dashText,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(
              color: dashMuted,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 24),
          ...children,
        ],
      ),
    );
  }

  Widget _dashboard(bool mobile) {
    final today = DateTime.now();
    final date = '${_monthName(today.month)} ${today.day}, ${today.year}';

    return _wrapPage(
      'Welcome Back, $userName',
      'Registered User • $date',
      mobile,
      [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF243F4D),
                Color(0xFF315B6C),
              ],
            ),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Milkfish Fry Counting System',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 9),
              const Text(
                'Upload an image of milkfish fry to prepare it for '
                'analysis and keep track of your uploaded samples.',
                style: TextStyle(
                  color: Color(0xFFD9E8ED),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _selectMenu(1),
                    icon: const Icon(Icons.upload_file),
                    label: const Text('Upload Image'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: dashBlue,
                      foregroundColor: dashTeal,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _selectMenu(2),
                    icon: const Icon(Icons.history),
                    label: const Text('View History'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Analysis Overview',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: dashText),
              ),
            ),
            IconButton(
              tooltip: 'Refresh dashboard',
              onPressed: isLoadingDashboard ? null : _refreshDashboard,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        if (dashboardError != null)
          _errorPanel(dashboardError!, _loadDashboardData),
        if (isLoadingDashboard)
          const LinearProgressIndicator(minHeight: 2),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 1100
                ? 4
                : constraints.maxWidth > 650 ? 2 : 1;
            return GridView.count(
              crossAxisCount: columns,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              childAspectRatio: columns == 1 ? 3.0 : 2.0,
              children: [
                _statCard('Images Uploaded', '$imagesUploaded', Icons.image_outlined, const Color(0xFFE2F5FC)),
                _statCard('Completed Analyses', '$completedAnalyses', Icons.analytics_outlined, const Color(0xFFE6F6ED)),
                _statCard('Pending Analyses', '$pendingAnalyses', Icons.hourglass_empty_rounded, const Color(0xFFFFF2DC)),
                _statCard('Total Milkfish Detected', '$totalDetectedMilkfish', Icons.set_meal_outlined, const Color(0xFFEDE8FC)),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        _panel(
  'Analysis Activity Summary',
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'See how many fry-counting analyses you completed each day.',
        style: TextStyle(
          color: dashMuted,
          fontSize: 12,
          height: 1.5,
        ),
      ),
      const SizedBox(height: 14),
      if (isLoadingHistory && analysisHistory.isEmpty)
        const Center(child: CircularProgressIndicator())
      else
        _dashboardAnalysisTrendChart(),
    ],
  ),
),
        const SizedBox(height: 20),
        _panel(
          'Recent Analyses',
          isLoadingDashboard && recentAnalyses.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(child: CircularProgressIndicator()),
                )
              : recentAnalyses.isEmpty
                  ? const Text('No completed analyses yet. Upload an image to get started.', style: TextStyle(color: dashMuted))
                  : Column(
                      children: recentAnalyses.map(_apiRecordTile).toList(),
                    ),
        ),
      ],
    );
  }

  Widget _imageAnalysisPage(bool mobile) {
    return _wrapPage(
      'Image Analysis',
      'Select an image of milkfish fry to upload.',
      mobile,
      [
        _panel(
          'Upload sample image',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (selectedImageBytes != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    selectedImageBytes!,
                    height: 240,
                    width: double.infinity,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  selectedFileName ?? 'Selected image',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: dashText,
                  ),
                ),
              ] else
                Container(
                  width: double.infinity,
                  height: 220,
                  decoration: BoxDecoration(
                    color: dashBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFDCE5E9),
                    ),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.cloud_upload_outlined,
                        color: dashBlue,
                        size: 55,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'No image selected',
                        style: TextStyle(
                          color: dashMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Choose an image file from your device.',
                        style: TextStyle(
                          color: dashMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ElevatedButton.icon(
                    onPressed: _pickImage,
                    icon: const Icon(Icons.upload_file),
                    label: const Text('Choose image'),
                  ),
                  OutlinedButton.icon(
  onPressed: selectedImageBytes == null
      ? null
      : () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => IdentifyScreen(
                initialImageBytes: selectedImageBytes!,
                initialFileName: selectedFileName ?? 'milkfish.jpg',
              ),
            ),
          ).then((_) {
            if (mounted) _refreshDashboard();
          });
        },
  icon: const Icon(Icons.analytics_outlined),
  label: const Text('Analyze image'),
),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      _panel(
  'How to Use',
  const Text(
    '1. Choose a clear image of milkfish fry.\n'
    '2. Click Analyze Image to start the detection process.\n'
    '3. View the detected fry count and analysis results.',
    style: TextStyle(
      color: dashMuted,
      height: 1.5,
    ),
  ),
),
      ],
    );
  }

  Widget _historyPage(bool mobile) {
    final query = searchText.trim().toLowerCase();
    final filtered = analysisHistory.where((record) {
      final name = (record['original_filename'] ?? '').toString().toLowerCase();
      return name.contains(query);
    }).toList();

    return _wrapPage(
      'Analysis History',
      'Review your saved milkfish fry analyses.',
      mobile,
      [
        Row(
          children: [
            const Expanded(child: Text('Saved Analysis Records', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: dashText))),
            IconButton(
              tooltip: 'Refresh history',
              onPressed: isLoadingHistory ? null : _loadAnalysisHistory,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        if (historyError != null) _errorPanel(historyError!, _loadAnalysisHistory),
        if (isLoadingHistory) const LinearProgressIndicator(minHeight: 2),
        const SizedBox(height: 12),
        _panel(
          'Analysis records (${analysisHistory.length})',
          isLoadingHistory && analysisHistory.isEmpty
              ? const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator()))
              : filtered.isEmpty
                  ? Text(query.isEmpty ? 'No saved analysis records yet.' : 'No records match "$searchText".', style: const TextStyle(color: dashMuted))
                  : Column(children: filtered.map(_apiRecordTile).toList()),
        ),
      ],
    );
  }

  Widget _reportsPage(bool mobile) {
    return _wrapPage(
      'Reports',
      'Summary of your saved analysis records.',
      mobile,
      [
        _panel(
          'Session summary',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Images uploaded: $imagesUploaded',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Completed analyses: $completedAnalyses',
                style: const TextStyle(color: dashMuted),
              ),
              const SizedBox(height: 8),
              Text(
                'Total milkfish detected: $totalDetectedMilkfish',
                style: const TextStyle(color: dashMuted),
              ),
              const SizedBox(height: 8),
              Text(
                'Pending analyses: $pendingAnalyses',
                style: const TextStyle(color: dashMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
 _panel(
  'Analysis Activity Summary',
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'See how many fry-counting analyses you completed each day.',
        style: TextStyle(
          color: dashMuted,
          fontSize: 12,
          height: 1.5,
        ),
      ),
      const SizedBox(height: 14),
      if (isLoadingHistory && analysisHistory.isEmpty)
        const Center(child: CircularProgressIndicator())
      else
        _dashboardAnalysisTrendChart(),
    ],
  ),
),
      ],
    );
  }



Future<void> _showChangePasswordDialog() async {
final otpController = TextEditingController();
final passwordController = TextEditingController();
final confirmController = TextEditingController();

bool otpSent = false;
bool isLoading = false;
bool obscurePassword = true;
bool obscureConfirm = true;

String? errorMessage;

await showDialog(
  context: context,
  barrierDismissible: false,
  builder: (dialogContext) {
    return StatefulBuilder(
      builder: (context, setDialogState) {
        Future<void> sendOtp() async {
          setDialogState(() {
            isLoading = true;
            errorMessage = null;
          });

          final result =
              await FryCountAuthService.requestChangePasswordOtp();

          setDialogState(() {
            isLoading = false;
            otpSent = result['success'] == true;
            errorMessage = result['success'] == true
                ? null
                : result['message'].toString();
          });
        }

        Future<void> confirmPassword() async {
          if (otpController.text.trim().length != 6) {
            setDialogState(() {
              errorMessage = 'Enter your 6-digit OTP.';
            });
            return;
          }

          if (passwordController.text.length < 8) {
            setDialogState(() {
              errorMessage =
                  'Password must be at least 8 characters.';
            });
            return;
          }

          if (passwordController.text != confirmController.text) {
            setDialogState(() {
              errorMessage = 'Passwords do not match.';
            });
            return;
          }

          setDialogState(() {
            isLoading = true;
            errorMessage = null;
          });

          final result =
              await FryCountAuthService.confirmChangePassword(
            otp: otpController.text.trim(),
            newPassword: passwordController.text,
          );

          if (result['success'] == true) {
            Navigator.pop(dialogContext);

            if (mounted) {
              ScaffoldMessenger.of(this.context).showSnackBar(
                SnackBar(
                  content: Text(result['message'].toString()),
                  backgroundColor: Colors.green,
                ),
              );
            }
          } else {
            setDialogState(() {
              isLoading = false;
              errorMessage = result['message'].toString();
            });
          }
        }

        return AlertDialog(
          title: const Text('Change Password'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'A verification code will be sent to your registered Gmail address.',
                    style: TextStyle(
                      color: dashMuted,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),

                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: isLoading ? null : sendOtp,
                      icon: const Icon(Icons.email_outlined),
                      label: Text(
                        otpSent ? 'Resend OTP' : 'Send OTP to Gmail',
                      ),
                    ),
                  ),

                  if (otpSent) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: otpController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: const InputDecoration(
                        labelText: '6-digit verification code',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.verified_user_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: passwordController,
                      obscureText: obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'New Password',
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          onPressed: () {
                            setDialogState(() {
                              obscurePassword = !obscurePassword;
                            });
                          },
                          icon: Icon(
                            obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: confirmController,
                      obscureText: obscureConfirm,
                      decoration: InputDecoration(
                        labelText: 'Confirm New Password',
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.lock_reset),
                        suffixIcon: IconButton(
                          onPressed: () {
                            setDialogState(() {
                              obscureConfirm = !obscureConfirm;
                            });
                          },
                          icon: Icon(
                            obscureConfirm
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),
                  ],

                  if (errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      errorMessage!,
                      style: const TextStyle(
                        color: Colors.red,
                        fontSize: 13,
                      ),
                    ),
                  ],

                  if (isLoading) ...[
                    const SizedBox(height: 16),
                    const LinearProgressIndicator(),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isLoading
                  ? null
                  : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            if (otpSent)
              ElevatedButton(
                onPressed: isLoading ? null : confirmPassword,
                child: const Text('Update Password'),
              ),
          ],
        );
      },
    );
  },
);

otpController.dispose();
passwordController.dispose();
confirmController.dispose();
}


  Widget _settingsPage(bool mobile) {
    return _wrapPage(
      'Settings',
      'Manage your displayed profile and session.',
      mobile,
      [
        _panel(
          'Profile',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Signed in as: $userName',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                
onPressed: () async {
  final controller = TextEditingController(
    text: userName,
  );

  final name = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Update display name'),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: 150,
        decoration: const InputDecoration(
          labelText: 'Name',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.pop(dialogContext),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(
              dialogContext,
              controller.text.trim(),
            );
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );

  controller.dispose();

  if (name == null || !mounted) return;

  if (name.length < 2 || name.length > 150) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Name must be 2 to 150 characters.'),
      ),
    );
    return;
  }

  final result =
      await FryCountAuthService.updateDisplayName(name);

  if (!mounted) return;

  if (result['success'] == true) {
    setState(() {
      userName = result['full_name'] ?? name;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result['message'] ?? 'Display name updated!',
        ),
      ),
    );
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result['message'] ?? 'Update failed.'),
      ),
    );
  }
},

                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit display name'),
                
              ),
        const SizedBox(height: 10),

OutlinedButton.icon(
onPressed: _showChangePasswordDialog,
icon: const Icon(Icons.lock_reset),
label: const Text('Change Password'),
),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _panel(
          'Session',
          const Text(
            'Your analysis records are retrieved from the FryCount database '
            'and are linked to your signed-in account.',
            style: TextStyle(
              color: dashMuted,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: () {
            FryCountAuthService.logout();
            Navigator.pushNamedAndRemoveUntil(
              context,
              '/login',
              (route) => false,
            );
          },
          icon: const Icon(Icons.logout),
          label: const Text('Log out'),
        ),
      ],
    );
  }

  Widget _statCard(
    String title,
    String value,
    IconData icon,
    Color tint,
  ) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: const Color(0xFFEDF0F2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              icon,
              color: dashTeal,
              size: 22,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              color: dashText,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            title,
            style: const TextStyle(
              color: dashMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _panel(String title, Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: const Color(0xFFEDF0F2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: dashText,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _errorPanel(String message, Future<void> Function() onRetry) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F0),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFF2C7C3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent),
          const SizedBox(width: 9),
          Expanded(child: Text(message, style: const TextStyle(color: dashText, fontSize: 12))),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }

  
Widget _apiRecordTile(Map<String, dynamic> record) {
  final fileName =
      (record['original_filename'] ?? 'Uploaded image').toString();

  final count = (record['milkfish_count'] as num?)?.toInt() ?? 0;

  final model = (record['model_name'] ?? 'YOLO11n').toString();

  final createdAt =
      DateTime.tryParse((record['created_at'] ?? '').toString());

  final dateText = createdAt == null
      ? 'Date unavailable'
      : createdAt.toLocal().toString().split('.').first;

  final densityMethod =
      (record['density_method'] ?? '').toString();

  final measurement =
      (record['measurement_value'] as num?)?.toDouble();

  final estimatedDensity =
      (record['estimated_density'] as num?)?.toDouble();

  final densityUnit = densityMethod == 'volume'
      ? 'fry/L'
      : densityMethod == 'area'
          ? 'fry/m²'
          : '';

  final methodText = densityMethod == 'volume'
      ? 'Water Volume'
      : densityMethod == 'area'
          ? 'Sampling Area'
          : 'Not recorded';

  final measurementText = measurement == null
      ? 'Not recorded'
      : '${measurement.toStringAsFixed(2)} ${densityMethod == 'volume' ? 'L' : densityMethod == 'area' ? 'm²' : ''}';

  return ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const CircleAvatar(
      backgroundColor: Color(0xFFE5F5FC),
      child: Icon(Icons.image_outlined, color: dashTeal),
    ),
    title: Text(
      fileName,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$dateText • $model'),
        const SizedBox(height: 5),
        Text(
          'Density Method: $methodText',
          style: const TextStyle(fontSize: 12),
        ),
        Text(
          'Measurement: $measurementText',
          style: const TextStyle(fontSize: 12),
        ),
        if (estimatedDensity != null)
          Text(
            'Estimated Density: ${estimatedDensity.toStringAsFixed(2)} $densityUnit',
            style: const TextStyle(
              color: Color(0xFF267A4A),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    ),
    trailing: Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFE6F6ED),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        '$count fry',
        style: const TextStyle(
          color: Color(0xFF267A4A),
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    ),
  );
}
}