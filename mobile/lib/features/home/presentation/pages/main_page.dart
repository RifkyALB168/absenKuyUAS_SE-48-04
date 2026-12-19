import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/api_config.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/database/database_helper.dart';
import '../../../attendance/domain/repositories/attendance_repository.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../event/presentation/pages/event_list_page.dart';
import '../../../group/data/datasources/group_remote_datasource.dart';
import '../../../group/domain/repositories/group_repository.dart';
import '../../../group/presentation/bloc/groups_cubit.dart';
import '../../../group/presentation/pages/my_groups_page.dart';
import '../../../history/data/datasources/history_remote_datasource.dart';
import '../../../history/domain/repositories/history_repository.dart';
import '../../../history/presentation/bloc/history_cubit.dart';
import '../../../history/presentation/bloc/history_state.dart';
import '../../../history/presentation/pages/attendance_history_page.dart';
import '../../../profile/data/datasources/profile_remote_datasource.dart';
import '../../../profile/domain/repositories/profile_repository.dart';
import '../../../profile/presentation/pages/profile_page.dart';
import '../../../notification/notifying_attendance_repository.dart';
import '../../../notification/reminder_sync.dart';

/// Halaman utama setelah login, berisi 4 tab dengan BottomNavigationBar
/// sesuai desain Figma (frame "Nav - Destination count: 4").
///
/// Beranda sementara menampilkan daftar UKM (M2). UKM aktif tersedia untuk
/// semua tab lewat [GroupsCubit]. Presensi dibuka dari Detail Kegiatan.
class MainPage extends StatefulWidget {
  const MainPage({
    super.key,
    this.attendanceRepository,
    this.groupRepository = const GroupRemoteDataSource(),
    this.reminders,
    this.historyRepository,
    this.profileRepository = const ProfileRemoteDataSource(),
  });

  final AttendanceRepository? attendanceRepository;
  final GroupRepository groupRepository;
  final HistoryRepository? historyRepository;
  final ProfileRepository profileRepository;

  /// Bawaan: [ReminderSync.instance].
  final ReminderSync? reminders;

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> with WidgetsBindingObserver {
  static const int _historyTabIndex = 2;

  int _currentIndex = 0;
  String? _authToken;
  late final HistoryRepository _historyRepository;
  late final HistoryCubit _historyCubit;

  static Future<String?> _sessionToken() async {
    final session = await DatabaseHelper.instance.getSession();
    return session?['token']?.toString();
  }

  @override
  void initState() {
    super.initState();
    _historyRepository =
        widget.historyRepository ??
        HistoryRemoteDataSource(
          baseUrl: Uri.parse(apiBaseUrl),
          accessToken: _sessionToken,
        );
    _historyCubit = HistoryCubit(_historyRepository)..loadHistory();
    _loadAuthToken();
    WidgetsBinding.instance.addObserver(this);
    _groups.load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _historyCubit.close();
    _groups.close();
    super.dispose();
  }

  Future<void> _loadAuthToken() async {
    try {
      final token = await _sessionToken();
      if (!mounted) return;
      if (token != _authToken) {
        setState(() => _authToken = token);
      }
    } catch (_) {
      // Abaikan jika penyimpanan sesi belum tersedia (mis. saat widget test).
    }
  }

  late final _groups = GroupsCubit(widget.groupRepository);
  late final _reminders = widget.reminders ?? ReminderSync.instance;

  // Konfirmasi presensi (M8) ditambahkan tanpa mengubah alur presensi.
  late final _attendance = switch (widget.attendanceRepository) {
    final repository? => NotifyingAttendanceRepository(
      repository,
      _reminders.gateway,
    ),
    null => null,
  };

  /// Jadwal atau akses UKM bisa berubah selama aplikasi di latar belakang.
  @override
  Future<void> didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state != AppLifecycleState.resumed) return;
    await _groups.refresh();
    if (mounted) _syncReminders(_groups.state);
  }

  void _syncReminders(GroupsState state) {
    // Daftar UKM lama setelah gagal memuat tidak boleh dipakai.
    if (state.status != GroupLoadStatus.loaded) return;
    _reminders.sync([for (final group in state.groups) group.id]);
  }

  List<_TabItem> get _tabs => <_TabItem>[
    // Beranda: UKM aktif (Khalifa, M2), lalu kegiatan (Ibnu, M3) dan skor
    // keaktifan (Daniartha, S3)
    _TabItem(
      label: 'Beranda',
      icon: Icons.home_rounded,
      page: MyGroupsPage(
        repository: widget.groupRepository,
        onReauthenticate: _reauthenticate,
      ),
    ),
    // Daftar kegiatan (Ibnu, M3)
    _TabItem(
      label: 'Kegiatan',
      icon: Icons.groups_rounded,
      page: BlocBuilder<GroupsCubit, GroupsState>(
        builder: (context, state) {
          if (state.failure case final failure?) {
            return Scaffold(
              appBar: AppBar(title: const Text('Kegiatan')),
              body: AppErrorView(
                failure: failure,
                onRetry: _groups.load,
                onReauthenticate: _reauthenticate,
              ),
            );
          }
          final group = state.active;
          if (group == null) {
            return Scaffold(
              appBar: AppBar(title: const Text('Kegiatan')),
              body: state.status == GroupLoadStatus.loading
                  ? const AppLoadingView(message: 'Memuat UKM...')
                  : const AppStateView.empty(
                      title: 'Belum ada UKM aktif',
                      message:
                          'Gabung ke UKM dari Beranda untuk melihat kegiatan.',
                    ),
            );
          }
          return EventListPage(
            group: group,
            attendanceRepository: _attendance,
            onReauthenticate: _reauthenticate,
          );
        },
      ),
    ),
    // Riwayat kehadiran (Daniartha, M6)
    _TabItem(
      label: 'Riwayat',
      icon: Icons.history_rounded,
      page: AttendanceHistoryPage(
        cubit: _historyCubit,
        repository: _historyRepository,
        authToken: _authToken,
        onReauthenticate: _reauthenticate,
      ),
    ),
    // Profil pengguna (Affan M1 & Daniartha DAN-05)
    _TabItem(
      label: 'Profil',
      icon: Icons.person_outline_rounded,
      page: ProfilePage(
        repository: widget.profileRepository,
        onReauthenticate: _reauthenticate,
      ),
    ),
  ];

  Future<void> _reauthenticate() async {
    final navigator = Navigator.of(context);
    await DatabaseHelper.instance.clearSession();
    if (!navigator.mounted) return;
    await navigator.pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(builder: (_) => const LoginPage()),
      (_) => false,
    );
  }

  void _onTabTapped(int index) {
    setState(() => _currentIndex = index);
    if (index == _historyTabIndex) {
      if (_authToken == null || _authToken!.trim().isEmpty) {
        _loadAuthToken();
      }
      if (_historyCubit.state.status != HistoryLoadStatus.loading) {
        if (_historyCubit.state.items.isEmpty) {
          _historyCubit.loadHistory();
        } else {
          _historyCubit.refresh();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Tombol back di tab selain Beranda kembali ke Beranda dulu,
    // baru keluar aplikasi jika ditekan lagi di Beranda.
    return BlocProvider<GroupsCubit>.value(
      value: _groups,
      child: BlocListener<GroupsCubit, GroupsState>(
        listenWhen: (previous, current) =>
            previous.status != current.status ||
            !listEquals(previous.groups, current.groups),
        listener: (_, state) => _syncReminders(state),
        child: PopScope(
          canPop: _currentIndex == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _onTabTapped(0);
          },
          child: Scaffold(
            backgroundColor: _pageBackground,
            // IndexedStack menjaga state tiap tab saat berpindah tab.
            body: IndexedStack(
              index: _currentIndex,
              children: [for (final tab in _tabs) tab.page],
            ),
            bottomNavigationBar: DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: _navBorder)),
              ),
              child: BottomNavigationBar(
                currentIndex: _currentIndex,
                onTap: _onTabTapped,
                type: BottomNavigationBarType.fixed,
                backgroundColor: Colors.white,
                elevation: 0,
                selectedItemColor: Theme.of(context).colorScheme.primary,
                unselectedItemColor: _navInactive,
                iconSize: 28,
                selectedFontSize: 13,
                unselectedFontSize: 13,
                selectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w600,
                ),
                items: [
                  for (final tab in _tabs)
                    BottomNavigationBarItem(
                      icon: Icon(tab.icon),
                      label: tab.label,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabItem {
  const _TabItem({required this.label, required this.icon, required this.page});

  final String label;
  final IconData icon;
  final Widget page;
}

// Warna dari desain Figma; dipindah ke core/theme saat tema bersama tersedia.
const Color _pageBackground = Color(0xFFF7F9FB);
const Color _navInactive = Color(0xFF374151);
const Color _navBorder = Color(0xFFE5E7EB);
