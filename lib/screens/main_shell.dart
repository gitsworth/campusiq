// lib/screens/main_shell.dart

import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/supabase_service.dart';
import 'announcements_screen.dart';
import 'schedule_screen.dart';
import 'notes_screen.dart';
import 'chatbot_screen.dart';
import 'students_screen.dart';
import 'class_setup_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  UserProfile? _profile;
  List<ClassRoom> _classes = [];
  ClassRoom? _activeClass;
  int _tab = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final profile = await SupabaseService.getProfile();
      if (profile == null) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      final classes = await SupabaseService.getMyClasses(profile.isAdmin);
      if (mounted) {
        setState(() {
          _profile = profile;
          _classes = classes;
          _activeClass = classes.isNotEmpty ? classes.first : null;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('INIT ERROR: $e'); // ← ONLY CHANGE
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onClassAdded(ClassRoom c) {
    setState(() {
      _classes.add(c);
      _activeClass = c;
    });
  }

  List<BottomNavigationBarItem> get _navItems {
    final items = [
      const BottomNavigationBarItem(
          icon: Icon(Icons.campaign_outlined),
          activeIcon: Icon(Icons.campaign),
          label: 'Announcements'),
      const BottomNavigationBarItem(
          icon: Icon(Icons.calendar_month_outlined),
          activeIcon: Icon(Icons.calendar_month),
          label: 'Schedule'),
      const BottomNavigationBarItem(
          icon: Icon(Icons.folder_outlined),
          activeIcon: Icon(Icons.folder),
          label: 'Notes'),
      const BottomNavigationBarItem(
          icon: Icon(Icons.chat_bubble_outline),
          activeIcon: Icon(Icons.chat_bubble),
          label: 'Chatbot'),
    ];
    if (_profile?.isAdmin == true) {
      items.add(const BottomNavigationBarItem(
          icon: Icon(Icons.people_outline),
          activeIcon: Icon(Icons.people),
          label: 'Students'));
    }
    return items;
  }

  Widget _body() {
    if (_profile == null) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 48, color: Colors.grey),
            SizedBox(height: 12),
            Text('Could not load profile.'),
            SizedBox(height: 8),
            Text('Please sign out and sign in again.',
                style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    if (_activeClass == null) {
      return ClassSetupScreen(
        isAdmin: _profile?.isAdmin ?? false,
        onClassReady: _onClassAdded,
      );
    }

    final screens = [
      AnnouncementsScreen(
          activeClass: _activeClass!, isAdmin: _profile?.isAdmin ?? false),
      ScheduleScreen(
          activeClass: _activeClass!, isAdmin: _profile?.isAdmin ?? false),
      NotesScreen(
          activeClass: _activeClass!, isAdmin: _profile?.isAdmin ?? false),
      ChatbotScreen(activeClass: _activeClass!),
      if (_profile?.isAdmin == true)
        StudentsScreen(activeClass: _activeClass!),
    ];
    return screens[_tab];
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Loading...', style: TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('CampusIQ'),
        actions: [
          if (_classes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: DropdownButton<String>(
                value: _activeClass?.id,
                underline: const SizedBox(),
                icon: const Icon(Icons.arrow_drop_down),
                items: [
                  ..._classes.map((c) => DropdownMenuItem(
                        value: c.id,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.class_, size: 16),
                            const SizedBox(width: 6),
                            Text(c.name,
                                style: const TextStyle(fontSize: 14)),
                          ],
                        ),
                      )),
                  if (_profile?.isAdmin == true && _classes.length < 3)
                    const DropdownMenuItem(
                      value: '__new__',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add, size: 16, color: Colors.blue),
                          SizedBox(width: 6),
                          Text('New class',
                              style: TextStyle(
                                  fontSize: 14, color: Colors.blue)),
                        ],
                      ),
                    ),
                  if (_profile?.isAdmin != true)
                    const DropdownMenuItem(
                      value: '__join__',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add, size: 16, color: Colors.blue),
                          SizedBox(width: 6),
                          Text('Join class',
                              style: TextStyle(
                                  fontSize: 14, color: Colors.blue)),
                        ],
                      ),
                    ),
                ],
                onChanged: (val) async {
                  if (val == '__new__') {
                    _showNewClassDialog();
                  } else if (val == '__join__') {
                    _showJoinClassDialog();
                  } else {
                    setState(() {
                      _activeClass =
                          _classes.firstWhere((c) => c.id == val);
                    });
                  }
                },
              ),
            ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
            onPressed: () async {
              await SupabaseService.signOut();
            },
          ),
        ],
      ),
      body: _body(),
      bottomNavigationBar: (_activeClass == null || _profile == null)
          ? null
          : BottomNavigationBar(
              currentIndex: _tab,
              onTap: (i) => setState(() => _tab = i),
              type: BottomNavigationBarType.fixed,
              selectedItemColor: Theme.of(context).colorScheme.primary,
              unselectedItemColor: Colors.grey,
              items: _navItems,
            ),
    );
  }

  Future<void> _showNewClassDialog() async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Create new class'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Class name',
            hintText: 'e.g. AI & ML Sem 4',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (ctrl.text.trim().isEmpty) return;
              Navigator.pop(context);
              try {
                final c =
                    await SupabaseService.createClass(ctrl.text.trim());
                _onClassAdded(c);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content:
                        Text('Class created! Share code: ${c.code}'),
                    duration: const Duration(seconds: 6),
                  ));
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(e.toString())));
                }
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  Future<void> _showJoinClassDialog() async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Join a class'),
        content: TextField(
          controller: ctrl,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Class code',
            hintText: 'e.g. XK9P2M',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (ctrl.text.trim().isEmpty) return;
              Navigator.pop(context);
              try {
                final c =
                    await SupabaseService.joinClass(ctrl.text.trim());
                _onClassAdded(c);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Joined ${c.name}!')));
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(e.toString())));
                }
              }
            },
            child: const Text('Join'),
          ),
        ],
      ),
    );
  }
}