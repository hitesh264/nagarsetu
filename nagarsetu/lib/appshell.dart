import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:nagarsetu/homepage.dart';
import 'package:nagarsetu/mycomplaints.dart';
import 'package:nagarsetu/noticeboard.dart';
import 'package:nagarsetu/profilescreen.dart';
import 'package:shared_preferences/shared_preferences.dart';


// --- Main Application Widget ---

/// The main entry point for the Citizen App UI.
/// Manages the state of the active bottom navigation tab.


/// The stateful widget that holds the current screen index and navigation logic.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;

  static final List<Widget> _widgetOptions = <Widget>[
    const HomeScreen(),
    const ComplaintsScreen(),
    NoticeBoardScreen(),
    const ProfileScreen(),
     
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void initState(){
    super.initState();

    _askPermission();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: _widgetOptions.elementAt(_selectedIndex),
      ),
      bottomNavigationBar: BottomNavigationBar(
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.list_alt_outlined),
            activeIcon: Icon(Icons.list_alt),
            label: 'Complaints',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.notifications_outlined),
            activeIcon: Icon(Icons.notifications),
            label: 'Notice Board',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
        currentIndex: _selectedIndex,
        selectedItemColor: Theme.of(context).primaryColor,
        unselectedItemColor: Colors.grey.shade500,
        type: BottomNavigationBarType.fixed, // ensures labels are always visible
        onTap: _onItemTapped,
        backgroundColor: Colors.white,
        elevation: 10,
      ),
    );
  }
}

// --- Screen Components ---

/// Home Screen: Quick report buttons and notice preview.
Future<void> _askPermission() async {
  final prefs = await SharedPreferences.getInstance();
  bool askedBefore = prefs.getBool('location_permission_asked') ?? false;

  if (askedBefore) {
    print('ℹ️ Already asked for location permission before.');
    return;
  }

  bool serviceEnabled;
  LocationPermission permission;

  serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    return Future.error('Location services are disabled.');
  }

  permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) {
      await prefs.setBool('location_permission_asked', true);
      return Future.error('Location permissions are denied');
    }
  }

  if (permission == LocationPermission.deniedForever) {
    await prefs.setBool('location_permission_asked', true);
    return Future.error(
      'Location permissions are permanently denied, cannot request again.');
  }

  // ✅ Mark that we’ve already asked
  await prefs.setBool('location_permission_asked', true);

  print('✅ Location permission granted');
}
