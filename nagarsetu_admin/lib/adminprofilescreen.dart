import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:nagarsetu_admin/authscreeen.dart';

// ===================================================================
// --- Admin Profile Screen ---
// ===================================================================

class AdminProfileScreen extends StatefulWidget {
  const AdminProfileScreen({super.key});

  @override
  State<AdminProfileScreen> createState() => _AdminProfileScreenState();
}

class _AdminProfileScreenState extends State<AdminProfileScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? _adminName;
  String? _adminCity;
  String? _adminEmail;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAdminData();
  }

  // --- Fetches admin data from Firebase Auth and Firestore ---
  Future<void> _loadAdminData() async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      if (mounted) setState(() => _isLoading = false);
      // Handle user not logged in case, though this screen shouldn't be reachable
      return;
    }

    try {
      // Fetch admin details from the 'admins' collection using email as the document ID
      final adminDoc = await _firestore.collection('admins').doc(user.email!).get();

      if (adminDoc.exists && mounted) {
        setState(() {
          _adminName = adminDoc.data()?['name'] ?? 'Admin';
          _adminCity = adminDoc.data()?['city'] ?? 'Unknown City';
          _adminEmail = user.email;
          _isLoading = false;
        });
      } else {
         if (mounted) setState(() {
            _adminName = 'Admin';
            _adminEmail = user.email;
            _adminCity = 'Not specified';
           _isLoading = false;
         });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed to load admin data: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  // --- Handles admin logout ---
  Future<void> _logout() async {
    await _auth.signOut();
    Navigator.pushAndRemoveUntil(context, CupertinoDialogRoute(builder: (context) => AdminAuthScreen(), context: context), (route) => false,);
    // The StreamBuilder in main.dart will automatically handle navigation
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Profile'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  padding: const EdgeInsets.all(24.0),
                  children: [
                    _buildProfileHeader(context),
                    const SizedBox(height: 32),
                    _buildDetailsCard(context),
                    const SizedBox(height: 24),
                    _buildLogoutButton(context),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildProfileHeader(BuildContext context) {
    return Column(
      children: [
        CircleAvatar(
          radius: 50,
          backgroundColor:
              Theme.of(context).colorScheme.primary.withOpacity(0.1),
          child: Text(
            _adminName?.isNotEmpty == true ? _adminName![0].toUpperCase() : 'A',
            style: TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _adminName ?? 'Admin',
          style: Theme.of(context)
              .textTheme
              .headlineMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          _adminEmail ?? 'No email',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(color: Colors.grey[600]),
        ),
      ],
    );
  }

  Widget _buildDetailsCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Admin Information", style: Theme.of(context).textTheme.titleLarge),
            const Divider(height: 24),
            _buildInfoRow(Icons.location_city, 'City', _adminCity ?? 'N/A'),
            const SizedBox(height: 12),
            _buildInfoRow(Icons.verified_user_outlined, 'Role', 'Administrator'),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
     return Row(
      children: [
        Icon(icon, color: Colors.grey[600], size: 20),
        const SizedBox(width: 16),
        Text(label, style: TextStyle(color: Colors.grey[700], fontWeight: FontWeight.bold)),
        const Spacer(),
        Text(value, style: const TextStyle(fontSize: 16)),
      ],
    );
  }


  Widget _buildLogoutButton(BuildContext context) {
    return OutlinedButton.icon(
      icon: const Icon(Icons.logout),
      label: const Text('Logout'),
      onPressed: _logout,
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.red,
        side: const BorderSide(color: Colors.red),
        minimumSize: const Size(double.infinity, 50),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
