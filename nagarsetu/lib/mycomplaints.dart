import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

// --- Data Model for a Complaint (Updated to include Staff Fields) ---
class Complaint {
  final String title;
  final String description;
  final String location;
  final String date;
  final String status;
  final String firstImageUrl; // Holds the first image URL for the list view
  final List<String> allImageUrls; // Holds all image URLs for the detail view
  final String? afterImageUrl; // Holds the optional "after" image
  final String ticketId; // The document ID from Firestore
  final IconData icon;
  final Color color;
  // NEW FIELDS
  final String? assignedTo; // Staff Name
  final String? assignedToID; // Staff ID

  Complaint({
    required this.title,
    required this.description,
    required this.location,
    required this.date,
    required this.status,
    required this.firstImageUrl,
    required this.allImageUrls,
    this.afterImageUrl,
    required this.ticketId,
    required this.icon,
    required this.color,
    this.assignedTo, 
    this.assignedToID, 
  });

  // Helper to map a category string to its corresponding icon and color
  static Map<String, dynamic> _getCategoryUI(String category) {
    switch (category) {
      case 'Road Issue':
        return {'icon': Icons.add_road_outlined, 'color': Colors.orange};
      case 'Streetlight':
        return {'icon': Icons.lightbulb_outline, 'color': Colors.amber};
      case 'Drainage':
        return {'icon': Icons.water_drop_outlined, 'color': Colors.blue};
      case 'Garbage':
        return {'icon': Icons.delete_outline, 'color': Colors.green};
      default:
        return {'icon': Icons.report_problem_outlined, 'color': Colors.grey};
    }
  }

  // Factory constructor to create a Complaint object from a Firestore document
  factory Complaint.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    final categoryUI = _getCategoryUI(data['category'] ?? '');

    // Get the list of images, and determine the first image for the list view
    List<String> images = List<String>.from(data['imageUrls'] ?? []);
    String firstImage = images.isNotEmpty
        ? images[0]
        : 'https://placehold.co/400x300/cccccc/FFFFFF?text=No+Image';

    // Format the Firestore Timestamp to a readable date string
    String formattedDate = 'Date unknown';
    if (data['createdAt'] != null) {
      final timestamp = data['createdAt'] as Timestamp;
      formattedDate = DateFormat('MMM dd, yyyy').format(timestamp.toDate());
    }

    return Complaint(
      title: data['title'] ?? 'No Title',
      description: data['description'] ?? 'No description provided.',
      location: data['location'] ?? 'No Location',
      date: formattedDate,
      status: data['status'] ?? 'Pending',
      firstImageUrl: firstImage,
      allImageUrls: images,
      afterImageUrl: data['afterImageUrl'],
      ticketId: doc.id,
      icon: categoryUI['icon'],
      color: categoryUI['color'],
      // MAPPING NEW FIELDS
      assignedTo: data['assignedTo'],
      assignedToID: data['assignedToID'],
    );
  }
}

// --- The Functional Complaints Screen ---
class ComplaintsScreen extends StatefulWidget {
  const ComplaintsScreen({super.key});

  @override
  State<ComplaintsScreen> createState() => _ComplaintsScreenState();
}

class _ComplaintsScreenState extends State<ComplaintsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<Complaint> _allComplaints = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _fetchUserComplaints();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // --- Fetches complaints for the current user from Firestore ---
  Future<void> _fetchUserComplaints() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final user = _auth.currentUser;
    if (user == null) {
      // If user is not logged in, stop loading and show empty lists
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final snapshot = await _firestore
          .collection('complaints')
          .where('userId', isEqualTo: user.uid)
          .orderBy('createdAt', descending: true)
          .get();

      final complaints =
          snapshot.docs.map((doc) => Complaint.fromFirestore(doc)).toList();

      if (mounted) {
        setState(() {
          _allComplaints = complaints;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed to load complaints: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Filter the master list of complaints into separate lists for each tab
    final pendingComplaints =
        _allComplaints.where((c) => c.status == 'Pending').toList();
    final inProgressComplaints =
        _allComplaints.where((c) => c.status == 'In Progress').toList();
    final resolvedComplaints =
        _allComplaints.where((c) => c.status == 'Resolved').toList();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'My Complaints',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold, color: const Color(0xFF333333)),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Theme.of(context).colorScheme.primary,
          unselectedLabelColor: Colors.grey[600],
          indicatorColor: Theme.of(context).colorScheme.primary,
          indicatorSize: TabBarIndicatorSize.tab,
          tabs: const [
            Tab(text: 'Pending'),
            Tab(text: 'In Progress'),
            Tab(text: 'Resolved'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildComplaintList(pendingComplaints),
                _buildComplaintList(inProgressComplaints),
                _buildComplaintList(resolvedComplaints),
              ],
            ),
    );
  }

  Widget _buildComplaintList(List<Complaint> complaints) {
    if (complaints.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.folder_off_outlined, size: 60, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              'No complaints here.',
              style: TextStyle(color: Colors.grey[600], fontSize: 16),
            ),
          ],
        ),
      );
    }
    // Added a RefreshIndicator to allow pull-to-refresh
    return RefreshIndicator(
      onRefresh: _fetchUserComplaints,
      child: ListView.builder(
        padding: const EdgeInsets.all(16.0),
        itemCount: complaints.length,
        itemBuilder: (context, index) {
          return _ComplaintCard(complaint: complaints[index]);
        },
      ),
    );
  }
}

// --- Reusable Complaint Card Widget ---
class _ComplaintCard extends StatelessWidget {
  final Complaint complaint;

  const _ComplaintCard({required this.complaint});

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Pending':
        return Colors.orange;
      case 'In Progress':
        return Colors.blue;
      case 'Resolved':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _getStatusColor(complaint.status);
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: Colors.white,
      shadowColor: Colors.black.withOpacity(0.05),
      margin: const EdgeInsets.only(bottom: 16.0),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          // Navigate to the new detail screen
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  ComplaintDetailScreen(complaint: complaint),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8.0),
                child: Image.network(
                  complaint.firstImageUrl,
                  width: 80,
                  height: 80,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                      width: 80, height: 80, color: Colors.grey[200]),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      complaint.title,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.location_on_outlined,
                            size: 14, color: Colors.grey[600]),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            complaint.location,
                            style: TextStyle(
                                color: Colors.grey[600], fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          complaint.date,
                          style:
                              TextStyle(color: Colors.grey[500], fontSize: 12),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            complaint.status,
                            style: TextStyle(
                                color: statusColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ===================================================================
// --- New Complaint Detail Screen (Updated) ---
// ===================================================================

class ComplaintDetailScreen extends StatelessWidget {
  final Complaint complaint;

  const ComplaintDetailScreen({super.key, required this.complaint});

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Pending':
        return Colors.orange;
      case 'In Progress':
        return Colors.blue;
      case 'Resolved':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Complaint Details'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // --- Status and Title ---
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                complaint.title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold, color: const Color(0xFF333333)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _getStatusColor(complaint.status).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  complaint.status,
                  style: TextStyle(
                    color: _getStatusColor(complaint.status),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),


          // --- Image Gallery ---
          if (complaint.allImageUrls.isNotEmpty)
            _buildImageGallery(context),

          const SizedBox(height: 24),

          // --- Details Card (including Ticket ID, Category, Date, Location, Description) ---
          _buildDetailsCard(context),

          const SizedBox(height: 24),

          // --- Staff Assignment (Shown if status is not Pending and assignedTo is available) ---
          if (complaint.status != 'Pending' && complaint.assignedTo != null && complaint.assignedTo!.isNotEmpty)
            _buildStaffAssignmentCard(context),

          const SizedBox(height: 24),

          // --- After Image (if resolved and available) ---
          if (complaint.status == 'Resolved' && complaint.afterImageUrl != null)
            _buildAfterImage(context),
        ],
      ),
    );
  }

  Widget _buildImageGallery(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Photos', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        SizedBox(
          height: 200,
          child: PageView.builder(
            itemCount: complaint.allImageUrls.length,
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    complaint.allImageUrls[index],
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, progress) {
                      return progress == null ? child : const Center(child: CircularProgressIndicator());
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return Container(color: Colors.grey[200], child: const Icon(Icons.error));
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDetailsCard(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey[200]!),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title is now at the top of the body
            _buildInfoRow(context, Icons.tag, 'Ticket ID', complaint.ticketId),
            const Divider(height: 24),
            // Replaced generic 'Status' row as status is now in the header
            _buildInfoRow(context, complaint.icon, 'Category', complaint.title),
            const Divider(height: 24),
            _buildInfoRow(context, Icons.calendar_today, 'Date Reported', complaint.date),
            const Divider(height: 24),
            _buildInfoRow(context, Icons.location_on, 'Location', complaint.location),
            const Divider(height: 24),
            _buildInfoRow(context, Icons.description_outlined, 'Description', complaint.description),
          ],
        ),
      ),
    );
  }
  
  // Staff Assignment Card
  Widget _buildStaffAssignmentCard(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.blue.shade50, // Light blue background to highlight assignment
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.blue.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Assigned Staff', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: Colors.blue.shade800)),
            const Divider(height: 16),
            _buildInfoRow(context, Icons.person_outline, 'Staff Name', complaint.assignedTo ?? 'N/A'),
            if (complaint.assignedToID != null && complaint.assignedToID!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16.0),
                child: _buildInfoRow(context, Icons.badge, 'Staff ID', complaint.assignedToID!),
              ),
          ],
        ),
      ),
    );
  }


  Widget _buildInfoRow(BuildContext context, IconData icon, String label, String value) {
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
              Text(value, style: Theme.of(context).textTheme.bodyLarge),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildAfterImage(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Work Completed Photo', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            complaint.afterImageUrl!,
            fit: BoxFit.cover,
            height: 200, // Fixed height for consistency
            width: double.infinity,
            loadingBuilder: (context, child, progress) {
              return progress == null ? child : Container(height: 200, child: const Center(child: CircularProgressIndicator()));
            },
            errorBuilder: (context, error, stackTrace) {
              return Container(height: 200, color: Colors.grey[200], child: const Icon(Icons.broken_image));
            },
          ),
        ),
      ],
    );
  }
}
