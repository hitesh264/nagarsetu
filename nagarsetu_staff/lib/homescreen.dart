import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nagarsetu_staff/complaintscreen.dart';
import 'package:nagarsetu_staff/profileScreen.dart';

// --- Data Models ---

class AssignedComplaint {
  final String id;
  final String title;
  final String location;
  final String status;
  final Timestamp createdAt;

  AssignedComplaint({
    required this.id,
    required this.title,
    required this.location,
    required this.status,
    required this.createdAt,
  });

  factory AssignedComplaint.fromDoc(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return AssignedComplaint(
      id: doc.id,
      title: data['title'] ?? 'No Title',
      location: data['location'] ?? 'No Location',
      status: data['status'] ?? 'N/A',
      createdAt: data['createdAt'] ?? Timestamp.now(),
    );
  }
}

// ===================================================================
// --- Staff Home Screen ---
// ===================================================================

class StaffHomeScreen extends StatefulWidget {
  const StaffHomeScreen({super.key});

  @override
  State<StaffHomeScreen> createState() => _StaffHomeScreenState();
}

class _StaffHomeScreenState extends State<StaffHomeScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  String? _staffName;

  @override
  void initState() {
    super.initState();
    _fetchStaffName();
  }

  Future<void> _fetchStaffName() async {
    final user = _auth.currentUser;
    if (user == null) return;

    // Assuming the staff's document ID in the 'staff' collection is their Firebase Auth UID
    final staffDoc =
        await FirebaseFirestore.instance.collection('staff').doc(user.uid).get();
    if (staffDoc.exists && mounted) {
      setState(() {
        _staffName = staffDoc.data()?['name'] ?? 'Staff Member';
      });
    }
  }

  // --- New method to fetch complaint details from a list of IDs ---
  Future<List<AssignedComplaint>> _fetchComplaintsFromIds(
      List<String> ids) async {
    if (ids.isEmpty) {
      return [];
    }

    // Firestore 'whereIn' queries are limited to 10 items.
    // For larger lists, you would need to batch the requests.
    final querySnapshot = await FirebaseFirestore.instance
        .collection('complaints')
        .where(FieldPath.documentId, whereIn: ids)
        .get();

    final complaints = querySnapshot.docs
        .map((doc) => AssignedComplaint.fromDoc(doc))
        .where((complaint) =>
            complaint.status ==
            'In Progress') // Filter for "In Progress" status
        .toList();

    complaints.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return complaints;
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Assigned Work'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: GestureDetector(
              onTap: () {
                // TODO: Navigate to the Staff Profile Detail Screen
                Navigator.push(context, MaterialPageRoute(builder: (context) => StaffProfileScreen()));
                
              },
              child: CircleAvatar(
                backgroundColor: Theme.of(context).colorScheme.primary,
                child: Text(
                  _staffName?.isNotEmpty == true
                      ? _staffName![0].toUpperCase()
                      : 'S',
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ],
      ),
      body: user == null
          ? const Center(child: Text('Please log in to see your work.'))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(
                    'Welcome, ${_staffName ?? '...'}!',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  // Stream the staff document to get the list of work IDs
                  child: StreamBuilder<DocumentSnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('staff')
                        .doc(user.uid)
                        .snapshots(),
                    builder: (context, staffSnapshot) {
                      if (staffSnapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (!staffSnapshot.hasData ||
                          !staffSnapshot.data!.exists) {
                        return const Center(
                            child: Text('Staff profile not found.'));
                      }

                      // Corrected field name from 'assignedComplaints' to 'Works Assigned'
                      final List<String> assignedWorkIds = List<String>.from(
                          staffSnapshot.data!.get('assignedComplaints') ?? []);

                      // Use a FutureBuilder to fetch the complaint details
                      return FutureBuilder<List<AssignedComplaint>>(
                        future: _fetchComplaintsFromIds(assignedWorkIds),
                        builder: (context, complaintSnapshot) {
                          if (complaintSnapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                                child: CircularProgressIndicator());
                          }
                          if (!complaintSnapshot.hasData ||
                              complaintSnapshot.data!.isEmpty) {
                            return const Center(
                              child: Text('You have no "In Progress" work.'),
                            );
                          }

                          final complaints = complaintSnapshot.data!;

                          return ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            itemCount: complaints.length,
                            itemBuilder: (context, index) {
                              final complaint = complaints[index];
                              return _buildWorkCard(context, complaint);
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildWorkCard(BuildContext context, AssignedComplaint complaint) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              Theme.of(context).colorScheme.primary.withOpacity(0.1),
          child:
              Icon(Icons.build, color: Theme.of(context).colorScheme.primary),
        ),
        title: Text(complaint.title,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(complaint.location,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Text(
              'Assigned on: ${DateFormat('dd MMM, yyyy').format(complaint.createdAt.toDate())}',
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
            context,
            CupertinoPageRoute(
              builder: (context) =>
                  StaffComplaintDetailScreen(complaintId: complaint.id),
            )),
      ),
    );
  }
}

