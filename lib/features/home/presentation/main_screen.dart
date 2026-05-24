import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'home_screen.dart';
import '../../sos/presentation/sos_screen.dart';
import '../../logger/presentation/history_screen.dart';
import '../../schedule/presentation/schedule_screen.dart';
import '../../context/presentation/screens/context_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 1; // 1 = Home (default initial screen)

  List<Widget> get _pages => [
        const ContextScreen(),
        const HomeScreen(),
        const SosScreen(),
        const HistoryScreen(),
        const ScheduleScreen(),
      ];

  List<NavigationDestination> get _destinations => [
        const NavigationDestination(icon: Icon(Icons.psychology), label: '情境'),
        const NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
        const NavigationDestination(
            icon: Icon(Icons.medical_services), label: 'SOS'),
        const NavigationDestination(
            icon: Icon(Icons.history), label: 'History'),
        const NavigationDestination(
            icon: Icon(Icons.calendar_today), label: '日程'),
      ];

  @override
  Widget build(BuildContext context) {
    final pages = _pages;
    final destinations = _destinations;
    final safeIndex = _currentIndex.clamp(0, pages.length - 1);
    return Scaffold(
      body: pages[safeIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        onDestinationSelected: (index) =>
            setState(() => _currentIndex = index),
        destinations: destinations,
      ),
    );
  }
}
