import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

// --- Data Models ---

// Represents a complaint that can be added to the showcase
class AchievableComplaint {
  final String id;
  final String title;
  final String location;
  final String category;

  AchievableComplaint({
    required this.id,
    required this.title,
    required this.location,
    required this.category,
  });

  factory AchievableComplaint.fromDoc(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return AchievableComplaint(
      id: doc.id,
      title: data['title'] ?? 'No Title',
      location: data['location'] ?? 'No Location',
      category: data['category'] ?? 'General',
    );
  }
}

// ===================================================================
// --- 1. Admin Recent Work / Achievements Screen ---
// ===================================================================

class AdminRecentWorkScreen extends StatefulWidget {
  const AdminRecentWorkScreen({super.key});

  @override
  State<AdminRecentWorkScreen> createState() => _AdminRecentWorkScreenState();
}

class _AdminRecentWorkScreenState extends State<AdminRecentWorkScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  // Based on your screenshot, we assume a single document holds the showcase list.
  final DocumentReference _showcaseRef =
      FirebaseFirestore.instance.collection('achivements').doc('cnRSZmW5NIGEPEV0TmBK');

  // --- Navigates to the screen for adding new achievements ---
  void _navigateToAddAchievement() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _AddAchievementScreen(showcaseRef: _showcaseRef),
      ),
    );
  }

  // --- Removes a complaint ID from the showcase array ---
  Future<void> _removeAchievement(String complaintId) async {
    try {
      await _showcaseRef.update({
        'achievement': FieldValue.arrayRemove([complaintId])
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Removed from showcase.'),
              backgroundColor: Colors.blue),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed to remove: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Recent Work'),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: _showcaseRef.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(
              child: Text('Showcase document not found.'),
            );
          }
      
          final List<String> achievementIds =
              List<String>.from(snapshot.data!.get('achievement') ?? []);

          if (achievementIds.isEmpty) {
            return const Center(
              child: Text('No work is currently on the showcase.'),
            );
          }
          
          // Now fetch the details of each complaint in the showcase
          return StreamBuilder<QuerySnapshot>(
            stream: _firestore.collection('complaints').where(FieldPath.documentId, whereIn: achievementIds).snapshots(),
            builder: (context, complaintSnapshot) {
               if (!complaintSnapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
               }
               final complaints = complaintSnapshot.data!.docs.map((doc) => AchievableComplaint.fromDoc(doc)).toList();

               return ListView.builder(
                padding: const EdgeInsets.all(8.0),
                itemCount: complaints.length,
                itemBuilder: (context, index) {
                  final complaint = complaints[index];
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    child: ListTile(
                      title: Text(complaint.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(complaint.location),
                      trailing: IconButton(
                        icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                        tooltip: 'Remove from Showcase',
                        onPressed: () => _removeAchievement(complaint.id),
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _navigateToAddAchievement,
        label: const Text('Add Work'),
        icon: const Icon(Icons.add),
      ),
    );
  }
}

// ===================================================================
// --- 2. Add Achievement Screen ---
// ===================================================================

class _AddAchievementScreen extends StatelessWidget {
  final DocumentReference showcaseRef;
  const _AddAchievementScreen({required this.showcaseRef});

  Future<void> _addAchievement(BuildContext context, String complaintId) async {
     try {
      await showcaseRef.update({
        'achievement': FieldValue.arrayUnion([complaintId])
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Added to showcase!'),
              backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed to add: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select a  Complaint'),
      ),
      body: StreamBuilder<QuerySnapshot>(
        // Fetch only complaints with 'Resolved' status
        stream: FirebaseFirestore.instance
            .collection('complaints')
            .where('status', isEqualTo: 'Resolved')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No resolved complaints found.'));
          }
          final complaints = snapshot.data!.docs
              .map((doc) => AchievableComplaint.fromDoc(doc))
              .toList();

          return ListView.builder(
            itemCount: complaints.length,
            itemBuilder: (context, index) {
              final complaint = complaints[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: ListTile(
                  title: Text(complaint.title),
                  subtitle: Text(complaint.location),
                  trailing: ElevatedButton(
                    child: const Text('Add'),
                    onPressed: () => _addAchievement(context, complaint.id),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
