import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nagarsetu_admin/appshell.dart';
import 'package:nagarsetu_admin/authscreeen.dart';


// --- Main App Entry Point ---
void main() async {
  WidgetsFlutterBinding.ensureInitialized(); // Ensures Flutter is ready
  await Firebase.initializeApp();            // Waits for Firebase to load
  runApp(const CivicConnectApp());
}
class CivicConnectApp extends StatelessWidget {
  const CivicConnectApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NagarSetu',
      debugShowCheckedModeBanner: false,
      // --- App Theme ---
      // We define the app's colors and fonts here to ensure consistency.
      theme: ThemeData(
        // The primary color for buttons, active icons, etc.
        primarySwatch: Colors.blue,
        // A soft, off-white background for a clean look.
        scaffoldBackgroundColor: const Color(0xFFF7F9FC),
        // Use the Poppins font for a modern and friendly feel.
        textTheme: GoogleFonts.poppinsTextTheme(Theme.of(context).textTheme),
        // Custom color scheme for more control.
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF4A90E2), // A trustworthy, modern blue
          secondary: Color(0xFF50E3C2), // A minty green accent
          onPrimary: Colors.white,
          background: Color(0xFFF7F9FC),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: Color(0xFF333333),
        ),
      ),
      home: const AdminAuthScreen(),
    );
  }
}