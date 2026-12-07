import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nagarsetu_admin/achivementscreeen.dart';
import 'package:nagarsetu_admin/employeescreen.dart';

// --- Data Models (Can be shared with other admin files) ---

class Complaint {
  final String id;
  final String title;
  final String description;
  final String category;
  final String subCategory;
  final String location;
  final String status;
  final Timestamp createdAt;
  final List<String> imageUrls;
  final String userName;
  final String userPhoneNo;
  final String? assignedTo;

  Complaint({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.subCategory,
    required this.location,
    required this.status,
    required this.createdAt,
    required this.imageUrls,
    required this.userName,
    required this.userPhoneNo,
    this.assignedTo,
  });

  factory Complaint.fromDoc(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Complaint(
      id: doc.id,
      title: data['title'] ?? 'No Title',
      description: data['description'] ?? '',
      category: data['category'] ?? 'Unknown',
      subCategory: data['subCategory'] ?? 'N/A',
      location: data['location'] ?? 'No Location',
      status: data['status'] ?? 'Pending',
      createdAt: data['createdAt'] ?? Timestamp.now(),
      imageUrls: List<String>.from(data['imageUrls'] ?? []),
      userName: data['userName'] ?? 'N/A',
      userPhoneNo: data['userPhoneNo'] ?? 'N/A',
      assignedTo: data['assignedTo'],
    );
  }
}

class StaffMember {
  final String id;
  final String name;

  StaffMember({required this.id, required this.name});

  factory StaffMember.fromDoc(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return StaffMember(id: doc.id, name: data['name'] ?? 'Unnamed Staff');
  }
}

class Remark {
  final String text;
  final Timestamp createdAt;
  final String by;

  Remark({required this.text, required this.createdAt, required this.by});

  factory Remark.fromDoc(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Remark(
      text: data['text'] ?? '',
      createdAt: data['createdAt'] ?? Timestamp.now(),
      by : data["by"] ?? ""
    );
  }
}

// ===================================================================
// --- 1. Admin Home Screen (Mobile) ---
// ===================================================================

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  Map<String, int> _pendingCounts = {};

  @override
  void initState() {
    super.initState();
    _fetchPendingCounts();
  }

  Future<void> _fetchPendingCounts() async {
    if (!mounted) return;
  

    const categories = ['Road Issue', 'Streetlight', 'Drainage', 'Garbage'];
    final counts = <String, int>{};

    try {
      for (String category in categories) {
        final snapshot =
            await FirebaseFirestore.instance
                .collection('complaints')
                .where('category', isEqualTo: category)
                .where('status', isEqualTo: 'Pending')
                .count()
                .get();
        counts[category] = snapshot.count!;
      }

      if (mounted) {
        setState(() {
          _pendingCounts = counts;
         
        });
      }
    } catch (e) {
      if (mounted) {
       
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load counts: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _navigateToComplaintList(String category) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AdminComplaintListScreen(category: category),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Admin Dashboard')),
      body: RefreshIndicator(
        onRefresh: _fetchPendingCounts,
        child: Column(
          children: [
            GridView.count(
              shrinkWrap: true,
              physics: NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              children: [
                _buildCategoryCard(
                  context,
                  title: 'Road Issue',
                  icon: Icons.add_road_outlined,
                  color: Colors.orange,
                  count: _pendingCounts['Road Issue'] ?? 0,
                ),
                _buildCategoryCard(
                  context,
                  title: 'Streetlight',
                  icon: Icons.lightbulb_outline,
                  color: Colors.amber,
                  count: _pendingCounts['Streetlight'] ?? 0,
                ),
                _buildCategoryCard(
                  context,
                  title: 'Drainage',
                  icon: Icons.water_drop_outlined,
                  color: Colors.blue,
                  count: _pendingCounts['Drainage'] ?? 0,
                ),
                _buildCategoryCard(
                  context,
                  title: 'Garbage',
                  icon: Icons.delete_outline,
                  color: Colors.green,
                  count: _pendingCounts['Garbage'] ?? 0,
                ),
              ],
            ),
            _buildbutton(
              context,
              title: "Add/Remove Achivement",
              action: () {
                Navigator.push(
                  context,
                  CupertinoPageRoute(
                    builder: (context) => AdminRecentWorkScreen(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildbutton(
    BuildContext context, {
    required String title,
    required GestureTapCallback action,
  }) {
    return InkWell(
      onTap: action,
      child: Container(
        width: double.infinity, // full width
        padding: const EdgeInsets.symmetric(vertical: 16),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.blueAccent, // button color
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          title,
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryCard(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Color color,
    required int count,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _navigateToComplaintList(title),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color.withOpacity(0.7), color],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: 40, color: Colors.white),
                    const Spacer(),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      '$count Pending',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              if (count > 0)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      count.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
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
// --- 2. Complaint List Screen (Mobile) ---
// ===================================================================

class AdminComplaintListScreen extends StatefulWidget {
  final String category;
  const AdminComplaintListScreen({super.key, required this.category});

  @override
  State<AdminComplaintListScreen> createState() =>
      _AdminComplaintListScreenState();
}

class _AdminComplaintListScreenState extends State<AdminComplaintListScreen> {
  String _selectedStatus = 'Pending';
  bool _isDescending = true; // true for Newest First

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.category} Complaints'),
        actions: [
          IconButton(
            icon: Icon(
              _isDescending ? Icons.arrow_downward : Icons.arrow_upward,
            ),
            tooltip: _isDescending ? 'Sort Oldest First' : 'Sort Newest First',
            onPressed: () {
              setState(() {
                _isDescending = !_isDescending;
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // --- Filter Chips ---
          Container(
            padding: const EdgeInsets.all(8.0),
            child: Wrap(
              spacing: 8,
              children:
                  ['Pending', 'In Progress', 'Resolved']
                      .map(
                        (status) => ChoiceChip(
                          label: Text(status),
                          selected: _selectedStatus == status,
                          onSelected: (selected) {
                            if (selected) {
                              setState(() => _selectedStatus = status);
                            }
                          },
                        ),
                      )
                      .toList(),
            ),
          ),
          // --- Complaint List ---
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream:
                  FirebaseFirestore.instance
                      .collection('complaints')
                      .where('category', isEqualTo: widget.category)
                      .where('status', isEqualTo: _selectedStatus)
                      .orderBy('createdAt', descending: _isDescending)
                      .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Text('No complaints for this filter.'),
                  );
                }

                final complaints =
                    snapshot.data!.docs
                        .map((doc) => Complaint.fromDoc(doc))
                        .toList();

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  itemCount: complaints.length,
                  itemBuilder: (context, index) {
                    final complaint = complaints[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      child: ListTile(
                        title: Text(
                          complaint.title,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          complaint.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Text(
                          DateFormat(
                            'dd MMM',
                          ).format(complaint.createdAt.toDate()),
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder:
                                  (context) => AdminComplaintDetailScreen(
                                    complaintId: complaint.id,
                                  ),
                            ),
                          );
                        },
                      ),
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
}

// ===================================================================
// --- 3. Complaint Detail Screen (Mobile) ---
// ===================================================================

class AdminComplaintDetailScreen extends StatefulWidget {
  final String complaintId;
  const AdminComplaintDetailScreen({super.key, required this.complaintId});

  @override
  State<AdminComplaintDetailScreen> createState() =>
      _AdminComplaintDetailScreenState();
}

class _AdminComplaintDetailScreenState
    extends State<AdminComplaintDetailScreen> {
  final _remarkController = TextEditingController();

  Future<void> _updateComplaintStatus(String newStatus) async {
    await FirebaseFirestore.instance
        .collection('complaints')
        .doc(widget.complaintId)
        .update({'status': newStatus});
  }

  Future<void> _assignToStaff(StaffMember staff) async {
    await FirebaseFirestore.instance
        .collection('complaints')
        .doc(widget.complaintId)
        .update({
          'assignedTo': staff.name,
          'assignedToId': staff.id,
          'status': 'In Progress',
        });
  }

  Future<void> _addRemark() async {
    if (_remarkController.text.trim().isEmpty) return;

    await FirebaseFirestore.instance
        .collection('complaints')
        .doc(widget.complaintId)
        .collection('remarks')
        .add({
          'text': _remarkController.text.trim(),
          'createdAt': FieldValue.serverTimestamp(),
          "by" : "admin"
          // You can add an author field here if you have admin profiles
        });

    _remarkController.clear();
    FocusScope.of(context).unfocus(); // Dismiss keyboard
  }

  @override
  void dispose() {
    _remarkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream:
          FirebaseFirestore.instance
              .collection('complaints')
              .doc(widget.complaintId)
              .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final complaint = Complaint.fromDoc(snapshot.data!);

        return Scaffold(
          appBar: AppBar(
            title: Text('Ticket #${complaint.id.substring(0, 6)}'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              if (complaint.imageUrls.isNotEmpty) ...[
                SizedBox(
                  height: 250,
                  child: PageView.builder(
                    itemCount: complaint.imageUrls.length,
                    itemBuilder:
                        (context, index) => Card(
                          clipBehavior: Clip.antiAlias,
                          child: Image.network(
                            complaint.imageUrls[index],
                            fit: BoxFit.cover,
                            errorBuilder: (c, e, s) => const Icon(Icons.error),
                            loadingBuilder:
                                (c, child, progress) =>
                                    progress == null
                                        ? child
                                        : const Center(
                                          child: CircularProgressIndicator(),
                                        ),
                          ),
                        ),
                  ),
                ),
                const SizedBox(height: 24),
              ],

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        complaint.title,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Chip(label: Text(complaint.subCategory)),
                      const Divider(height: 24),
                      _buildInfoRow(
                        Icons.calendar_today,
                        "Reported on",
                        DateFormat(
                          'dd MMM yyyy, hh:mm a',
                        ).format(complaint.createdAt.toDate()),
                      ),
                      const SizedBox(height: 12),
                      _buildInfoRow(
                        Icons.location_on_outlined,
                        "Location",
                        complaint.location,
                      ),
                      const SizedBox(height: 12),
                      if (complaint.description.isNotEmpty) ...[
                        _buildInfoRow(
                          Icons.description_outlined,
                          "Description",
                          complaint.description,
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Citizen Details",
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 16),
                      _buildInfoRow(
                        Icons.person_outline,
                        "Reported By",
                        complaint.userName,
                      ),
                      const SizedBox(height: 12),
                      _buildInfoRow(
                        Icons.phone_outlined,
                        "Contact",
                        complaint.userPhoneNo,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Actions",
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 16),
                      _buildStatusAction(context, complaint.status),
                      const Divider(height: 24),
                      _buildAssignAction(
                        context,
                        complaint.assignedTo,
                        complaint.category,
                        complaint.id,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              _buildRemarksSection(context),
            ],
          ),
        );
      },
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
              Text(
                label,
                style: TextStyle(
                  color: Colors.grey[700],
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(value),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatusAction(BuildContext context, String currentStatus) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Status", style: TextStyle(fontWeight: FontWeight.bold)),
            Text(currentStatus),
          ],
        ),
        OutlinedButton(
          child: const Text("Update"),
          onPressed: () => _showUpdateStatusDialog(context, currentStatus),
        ),
      ],
    );
  }

  Widget _buildAssignAction(
    BuildContext context,
    String? currentAssignee,
    String category,
    String complaintId,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Assigned To",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(currentAssignee ?? "Unassigned"),
          ],
        ),
        OutlinedButton(
          child: const Text("Assign"),
          onPressed:
              () => Navigator.push(
                context,
                CupertinoPageRoute(
                  builder:
                      (context) => StaffManagementScreen(
                        complaintCategory: category,
                        complaintIdToAssign: complaintId,
                      ),
                ),
              ),
        ),
      ],
    );
  }

  Widget _buildRemarksSection(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Remarks", style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            StreamBuilder<QuerySnapshot>(
              stream:
                  FirebaseFirestore.instance
                      .collection('complaints')
                      .doc(widget.complaintId)
                      .collection('remarks')
                      .orderBy('createdAt', descending: true)
                      .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const SizedBox.shrink();
                final remarks =
                    snapshot.data!.docs
                        .map((doc) => Remark.fromDoc(doc))
                        .toList();
                if (remarks.isEmpty) return const Text("No remarks yet.");

                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: remarks.length,
                  itemBuilder: (context, index) {
                    final remark = remarks[index];
                    return Column(
                      children: [
                        ListTile(
                          title: Text(remark.text),
                          subtitle: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(remark.by),
                              Text(
                                DateFormat(
                                  'dd MMM, hh:mm a',
                                ).format(remark.createdAt.toDate()),
                              ),
                            ],
                          ),
                        ),
                        Divider()
                      ],
                    );
                  },
                );
              },
            ),
          
            TextField(
              autofocus: false,
              onTapOutside: (event) => FocusScope.of(context).unfocus(),
              controller: _remarkController,
              decoration: InputDecoration(
                labelText: "Add a new remark",
                suffixIcon: IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: _addRemark,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showUpdateStatusDialog(BuildContext context, String currentStatus) {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Wrap(
          children:
              ['Pending', 'In Progress', 'Resolved'].map((status) {
                return ListTile(
                  title: Text(status),
                  onTap: () {
                    _updateComplaintStatus(status);
                    Navigator.pop(context);
                  },
                );
              }).toList(),
        );
      },
    );
  }

  void _showAssignStaffDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return FutureBuilder<QuerySnapshot>(
          future: FirebaseFirestore.instance.collection('staff').get(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final staffMembers =
                snapshot.data!.docs
                    .map((doc) => StaffMember.fromDoc(doc))
                    .toList();
            return ListView.builder(
              itemCount: staffMembers.length,
              itemBuilder: (context, index) {
                final staff = staffMembers[index];
                return ListTile(
                  title: Text(staff.name),
                  onTap: () {
                    _assignToStaff(staff);
                    Navigator.pop(context);
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}
