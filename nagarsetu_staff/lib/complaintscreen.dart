import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

// --- Data Models ---

class ComplaintDetail {
  final String id;
  final String title;
  final String description;
  final String location;
  final String status;
  final Timestamp createdAt;
  final List<String> imageUrls;
  final String? afterImageUrl;
  final GeoPoint geopoint;

  ComplaintDetail({
    required this.id,
    required this.title,
    required this.description,
    required this.location,
    required this.status,
    required this.createdAt,
    required this.imageUrls,
    this.afterImageUrl,
    required this.geopoint,
  });

  factory ComplaintDetail.fromDoc(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return ComplaintDetail(
      id: doc.id,
      title: data['title'] ?? 'No Title',
      description: data['description'] ?? '',
      location: data['location'] ?? 'No Location',
      status: data['status'] ?? 'N/A',
      createdAt: data['createdAt'] ?? Timestamp.now(),
      imageUrls: List<String>.from(data['imageUrls'] ?? []),
      afterImageUrl: data['afterImageUrl'],
      geopoint: data['geopoint'] ?? const GeoPoint(0, 0),
    );
  }
}

class Remark {
  final String text;
  final Timestamp createdAt;
  Remark({required this.text, required this.createdAt});

  factory Remark.fromDoc(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Remark(
      text: data['text'] ?? '',
      createdAt: data['createdAt'] ?? Timestamp.now(),
    );
  }
}

// ===================================================================
// --- Staff Complaint Detail Screen ---
// ===================================================================

class StaffComplaintDetailScreen extends StatefulWidget {
  final String complaintId;
  const StaffComplaintDetailScreen({super.key, required this.complaintId});

  @override
  State<StaffComplaintDetailScreen> createState() =>
      _StaffComplaintDetailScreenState();
}

class _StaffComplaintDetailScreenState
    extends State<StaffComplaintDetailScreen> {
  final _remarkController = TextEditingController();
  XFile? _resolvedImageFile;
  bool _isSubmitting = false;

  // --- Opens Google Maps with the complaint's coordinates ---
  Future<void> _openMaps(GeoPoint location) async {
    final url =
        'https://www.google.com/maps/search/?api=1&query=${location.latitude},${location.longitude}';
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    } else {
      _showErrorSnackBar('Could not open maps.');
    }
  }

  // --- Opens camera to capture the "after" image ---
  Future<void> _captureResolvedImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image =
        await picker.pickImage(source: ImageSource.camera, imageQuality: 70);
    if (image != null) {
      setState(() => _resolvedImageFile = image);
    }
  }

  // --- Adds a remark to the complaint's sub-collection ---
  Future<void> _addRemark() async {
    if (_remarkController.text.trim().isEmpty) return;
    try {
      await FirebaseFirestore.instance
          .collection('complaints')
          .doc(widget.complaintId)
          .collection('remarks')
          .add({
        'text': _remarkController.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      _remarkController.clear();
      FocusScope.of(context).unfocus();
    } catch (e) {
      _showErrorSnackBar('Failed to add remark: $e');
    }
  }

  // --- Marks the complaint as resolved ---
  Future<void> _markAsResolved() async {
    if (_resolvedImageFile == null) {
      _showErrorSnackBar('Please upload a photo of the completed work.');
      return;
    }
    setState(() => _isSubmitting = true);

    try {
      final WriteBatch batch = FirebaseFirestore.instance.batch();

      // 1. Upload the "after" image
      final storageRef = FirebaseStorage.instance.ref();
      final imageRef = storageRef
          .child('resolved_images/${DateTime.now().toIso8601String()}.jpg');
      await imageRef.putFile(File(_resolvedImageFile!.path));
      final afterImageUrl = await imageRef.getDownloadURL();

      // 2. Prepare the complaint document update
      final complaintRef = FirebaseFirestore.instance
          .collection('complaints')
          .doc(widget.complaintId);
      batch.update(complaintRef, {
        'status': 'Resolved',
        'afterImageUrl': afterImageUrl,
      });
      
      // 3. (Optional) Add the final remark
      if (_remarkController.text.trim().isNotEmpty) {
        final remarkRef = complaintRef.collection('remarks').doc();
         batch.set(remarkRef, {
            'text': _remarkController.text.trim(),
            'createdAt': FieldValue.serverTimestamp(),
         });
      }
      
      // 4. Commit all changes at once
      await batch.commit();

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Work marked as resolved!'),
              backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      _showErrorSnackBar('Failed to resolve complaint: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Complaint Details')),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('complaints')
            .doc(widget.complaintId)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final complaint = ComplaintDetail.fromDoc(snapshot.data!);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildDetailsCard(context, complaint),
              const SizedBox(height: 24),
              _buildActionsCard(context, complaint),
              const SizedBox(height: 24),
              if (complaint.status == 'In Progress')
                 _buildResolutionCard(context),
              const SizedBox(height: 24),
              _buildRemarksSection(context),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDetailsCard(BuildContext context, ComplaintDetail complaint) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(complaint.title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Chip(label: Text(complaint.status)),
            const Divider(height: 24),
            Text(complaint.description),
          ],
        ),
      ),
    );
  }

   Widget _buildActionsCard(BuildContext context, ComplaintDetail complaint) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
             if (complaint.imageUrls.isNotEmpty) ...[
                 SizedBox(
                  height: 150,
                  child: PageView.builder(
                    itemCount: complaint.imageUrls.length,
                    itemBuilder: (context, index) => ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(complaint.imageUrls[index], fit: BoxFit.cover),
                    ),
                  ),
                ),
                const Divider(height: 24),
              ],
            _buildInfoRow(Icons.location_on_outlined, "Location", complaint.location),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.directions),
                label: const Text('Get Directions'),
                onPressed: () => _openMaps(complaint.geopoint),
              ),
            ),
          ],
        ),
      ),
    );
   }

  Widget _buildResolutionCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Complete the Work', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            _resolvedImageFile == null
                ? Center(
                  child: OutlinedButton.icon(
                      icon: const Icon(Icons.camera_alt),
                      label: const Text('Add Resolved Photo'),
                      onPressed: _captureResolvedImage,
                    ),
                )
                : ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(File(_resolvedImageFile!.path))
                ),
            const SizedBox(height: 16),
             TextField(
              controller: _remarkController,
              decoration: const InputDecoration(
                labelText: "Add final remark (optional)",
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
             ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _isSubmitting || _resolvedImageFile == null ? null : _markAsResolved,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
              child: _isSubmitting
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Mark as Resolved'),
            ),
          ],
        ),
      ),
    );
  }
  
   Widget _buildRemarksSection(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
             Text("Remarks History", style: Theme.of(context).textTheme.titleLarge),
             const SizedBox(height: 8),
             StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('complaints').doc(widget.complaintId).collection('remarks').orderBy('createdAt', descending: true).snapshots(),
              builder: (context, snapshot) {
                if(!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                if(snapshot.data!.docs.isEmpty) return const Text("No remarks yet.");

                final remarks = snapshot.data!.docs.map((doc) => Remark.fromDoc(doc)).toList();

                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: remarks.length,
                  itemBuilder: (context, index) {
                    final remark = remarks[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(remark.text),
                      subtitle: Text(DateFormat('dd MMM, hh:mm a').format(remark.createdAt.toDate())),
                    );
                  },
                );
              },
             ),
             const Divider(),
             TextField(
              controller: _remarkController,
              decoration: InputDecoration(
                labelText: "Add a new remark",
                suffixIcon: IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: _addRemark,
                )
              ),
             )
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
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: Colors.grey[700], fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(value),
            ],
          ),
        ),
      ],
    );
  }
}

