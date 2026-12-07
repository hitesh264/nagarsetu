import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:nagarsetu_staff/authscreeen.dart';

// --- Data Model for the Staff Member Profile ---
class StaffMemberProfile {
  final String name;
  final String email;
  final String phoneNo;
  final String department;
  final String designation;

  StaffMemberProfile({
    required this.name,
    required this.email,
    required this.phoneNo,
    required this.department,
    required this.designation,
  });

  factory StaffMemberProfile.fromDoc(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return StaffMemberProfile(
      name: data['name'] ?? 'Staff Member',
      email: data['email'] ?? 'No Email Provided',
      phoneNo: data['phoneNo'] ?? 'No Phone Provided',
      department: data['department'] ?? 'N/A',
      designation: data['designation'] ?? 'N/A',
    );
  }
}

// ===================================================================
// --- Staff Profile Screen ---
// ===================================================================

class StaffProfileScreen extends StatefulWidget {
  const StaffProfileScreen({super.key});

  @override
  State<StaffProfileScreen> createState() => _StaffProfileScreenState();
}

class _StaffProfileScreenState extends State<StaffProfileScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  StaffMemberProfile? _staffProfile;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStaffData();
  }

  // --- Fetches staff data from Firestore ---
  Future<void> _loadStaffData() async {
    final user = _auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final staffDoc = await _firestore.collection('staff').doc(user.uid).get();

      if (staffDoc.exists && mounted) {
        setState(() {
          _staffProfile = StaffMemberProfile.fromDoc(staffDoc);
          _isLoading = false;
        });
      } else {
        if (mounted) {
          setState(() => _isLoading = false);
          _showErrorSnackBar('Could not find your staff profile.');
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showErrorSnackBar('Failed to load profile: $e');
      }
    }
  }

  // --- Handles user logout ---
  Future<void> _logout() async {
    await _auth.signOut();
    // Assuming your login screen is the root and will be shown automatically
  }
    

  void _showErrorSnackBar(String message) {
     ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _staffProfile == null
              ? const Center(child: Text('Could not load profile data.'))
              : ListView(
                  padding: const EdgeInsets.all(16.0),
                  children: [
                    _buildProfileHeader(context),
                    const SizedBox(height: 32),
                    _buildDetailsCard(context),
                    const SizedBox(height: 48),
                    _buildLogoutButton(context),
                  ],
                ),
    );
  }

  Widget _buildProfileHeader(BuildContext context) {
    return Column(
      children: [
        CircleAvatar(
          radius: 50,
          backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
          child: Text(
            _staffProfile!.name.isNotEmpty ? _staffProfile!.name[0].toUpperCase() : 'S',
            style: TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _staffProfile!.name,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          _staffProfile!.designation,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.grey[600]),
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
            Text("Staff Information", style: Theme.of(context).textTheme.titleLarge),
            const Divider(height: 24),
            _buildInfoRow(Icons.email_outlined, 'Email', _staffProfile!.email),
            const SizedBox(height: 16),
            _buildInfoRow(Icons.phone_outlined, 'Contact', _staffProfile!.phoneNo),
             const SizedBox(height: 16),
            _buildInfoRow(Icons.business_outlined, 'Department', _staffProfile!.department),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Colors.grey[600], size: 20),
        const SizedBox(width: 16),
        Text(label, style: TextStyle(color: Colors.grey[700], fontWeight: FontWeight.bold)),
        const Spacer(),
        Expanded(
          flex: 2,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 16),
            overflow: TextOverflow.ellipsis,
          ),
        ),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
