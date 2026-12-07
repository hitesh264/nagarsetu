import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

// --- Data Models ---

// A detailed model for a staff member, matching your Firestore structure
class StaffMember {
  final String id;
  final String name;
  final String department;
  final String designation;
  final String phoneNo;
  final List<String> worksAssigned; // List of complaint IDs

  StaffMember({
    required this.id,
    required this.name,
    required this.department,
    required this.designation,
    required this.phoneNo,
    required this.worksAssigned,
  });

  factory StaffMember.fromDoc(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return StaffMember(
      id: doc.id,
      name: data['name'] ?? 'Unnamed Staff',
      department: data['department'] ?? 'N/A',
      designation: data['designation'] ?? 'N/A',
      phoneNo: data['phoneNo'] ?? 'N/A',
      worksAssigned: List<String>.from(data['Works Assigned'] ?? []),
    );
  }
}

// A simple model for complaints, used in assignment lists
class SimpleComplaint {
  final String id;
  final String title;
  final String location;
  final String status;

  SimpleComplaint(
      {required this.id, required this.title, required this.location, required this.status});

  factory SimpleComplaint.fromDoc(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return SimpleComplaint(
      id: doc.id,
      title: data['title'] ?? 'No Title',
      location: data['location'] ?? 'No Location',
      status: data['status'] ?? 'N/A',
    );
  }
}

// ===================================================================
// --- 1. Staff Management Screen (Dual-Purpose) ---
// ===================================================================

class StaffManagementScreen extends StatefulWidget {
  final String? complaintIdToAssign; // If not null, screen is in "assignment mode"
  final String? complaintCategory;

  const StaffManagementScreen({super.key, this.complaintIdToAssign, this.complaintCategory});

  @override
  State<StaffManagementScreen> createState() => _StaffManagementScreenState();
}

class _StaffManagementScreenState extends State<StaffManagementScreen> {
  String? _selectedDept;
  String? _selectedDesignation;
  bool _sortByAssignedWorks = false; // false = A-Z, true = by work count

  // Predefined filter options
  final List<String> _departments = ['Road Department', 'Electrical', 'Sanitation', 'Water Works'];
  final List<String> _designations = ['Sr. Engineer', 'Jr. Engineer', 'Line Man', 'Supervisor'];
  
  bool get _isAssignmentMode => widget.complaintIdToAssign != null;

  @override
  void initState() {
    super.initState();
    // If in assignment mode, pre-filter by the complaint's category/department
    if(_isAssignmentMode && widget.complaintCategory != null) {
      if(widget.complaintCategory == 'Road Issue') _selectedDept = 'Road Department';
      if(widget.complaintCategory == 'Streetlight') _selectedDept = 'Electrical';
      if(widget.complaintCategory == 'Drainage') _selectedDept = 'Water Works';
      if(widget.complaintCategory == 'Garbage') _selectedDept = 'Sanitation';
    }
  }

  Future<void> _assignWork(BuildContext context, StaffMember staff) async {
    if (widget.complaintIdToAssign == null) return;
    
    final complaintRef = FirebaseFirestore.instance.collection('complaints').doc(widget.complaintIdToAssign!);
    final staffRef = FirebaseFirestore.instance.collection('staff').doc(staff.id);

    WriteBatch batch = FirebaseFirestore.instance.batch();

    batch.update(complaintRef, {
      'status': 'In Progress',
      'assignedTo': staff.name,
      'assignedToId': staff.id,
    });
    
    batch.update(staffRef, {
      'assignedComplaints': FieldValue.arrayUnion([widget.complaintIdToAssign!])
    });

    await batch.commit();
    
    if(context.mounted) {
       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Assigned to ${staff.name}'), backgroundColor: Colors.green));
       Navigator.pop(context); // Go back to the complaint detail screen
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isAssignmentMode ? 'Assign Complaint' : 'Staff Management'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildFilterBar(),
            Expanded(child: _buildStaffList()),
          ],
        ),
      ),
    );
  }

 Widget _buildFilterBar() {
    return Card(
      margin: const EdgeInsets.all(8.0),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Filters & Sorting', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            // --- Vertically stacked dropdowns to prevent overflow ---
            DropdownButtonFormField<String>(
              value: _selectedDept,
              decoration: InputDecoration(
                labelText: 'Department',
                prefixIcon: const Icon(Icons.business_outlined),
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
              items: _departments.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(),
              onChanged: (val) => setState(() => _selectedDept = val),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedDesignation,
              decoration: InputDecoration(
                labelText: 'Designation',
                prefixIcon: const Icon(Icons.badge_outlined),
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
              items: _designations.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(),
              onChanged: (val) => setState(() => _selectedDesignation = val),
            ),
            const Divider(height: 24),
            SwitchListTile(
              title: const Text('Sort by Workload'),
           
              value: _sortByAssignedWorks,
              onChanged: (value) {
                setState(() => _sortByAssignedWorks = value);
              },
              contentPadding: EdgeInsets.zero,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                icon: const Icon(Icons.clear_all, size: 18),
                label: const Text('Clear All Filters'),
                onPressed: () {
                  setState(() {
                    _selectedDept = null;
                    _selectedDesignation = null;
                    _sortByAssignedWorks = false;
                  });
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildStaffList() {
    Query query = FirebaseFirestore.instance.collection('staff');

    if (_selectedDept != null) {
      query = query.where('department', isEqualTo: _selectedDept);
    }
    if (_selectedDesignation != null) {
      query = query.where('designation', isEqualTo: _selectedDesignation);
    }
    if(!_sortByAssignedWorks) {
       query = query.orderBy('name');
    }
    
    return StreamBuilder<QuerySnapshot>(
      stream: query.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text('No staff found with selected filters.'));
        }

        List<StaffMember> staffList = snapshot.data!.docs.map((doc) => StaffMember.fromDoc(doc)).toList();

        if(_sortByAssignedWorks) {
          staffList.sort((a, b) => a.worksAssigned.length.compareTo(b.worksAssigned.length));
        }
        
        return ListView.builder(
          padding: const EdgeInsets.all(8),
          itemCount: staffList.length,
          itemBuilder: (context, index) {
            final staff = staffList[index];
            return Card(
              margin: const EdgeInsets.symmetric(vertical: 5),
              child: ListTile(
                leading: CircleAvatar(child: Text(staff.name.isNotEmpty ? staff.name[0] : '')),
                title: Text(staff.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${staff.designation} | ${staff.department}'),
                trailing: _isAssignmentMode
                ? ElevatedButton(
                    child: const Text('Assign'),
                    onPressed: () => _assignWork(context, staff),
                  )
                : Chip(
                  label: Text('${staff.worksAssigned.length} assigned'),
                  backgroundColor: staff.worksAssigned.length > 5 ? Colors.red.shade100 : Colors.green.shade100,
                ),
                onTap: _isAssignmentMode ? () => _assignWork(context, staff) : () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => StaffDetailScreen(staff: staff)),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}


class StaffDetailScreen extends StatelessWidget {
  final StaffMember staff;
  const StaffDetailScreen({super.key, required this.staff});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(staff.name),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildDetailCard(context),
          const SizedBox(height: 24),
          _buildAssignedWorks(context),
        ],
      ),
    );
  }

  Widget _buildDetailCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Employee Details", style: Theme.of(context).textTheme.titleLarge),
            const Divider(height: 24),
            _buildInfoRow(Icons.person, 'Employee ID', staff.id),
            const SizedBox(height: 12),
            _buildInfoRow(Icons.badge_outlined, 'Designation', staff.designation),
            const SizedBox(height: 12),
            _buildInfoRow(Icons.business_outlined, 'Department', staff.department),
            const SizedBox(height: 12),
            _buildInfoRow(Icons.phone_outlined, 'Contact', staff.phoneNo),
          ],
        ),
      ),
    );
  }

  Widget _buildAssignedWorks(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Current Assigned Work (${staff.worksAssigned.length})", style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        staff.worksAssigned.isEmpty
        ? const Card(child: ListTile(title: Text("No work assigned.")))
        : StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('complaints').where(FieldPath.documentId, whereIn: staff.worksAssigned).snapshots(),
          builder: (context, snapshot) {
            if(!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            
            final complaints = snapshot.data!.docs.map((doc) => SimpleComplaint.fromDoc(doc)).toList();

            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: complaints.length,
              itemBuilder: (context, index) {
                final complaint = complaints[index];
                return Card(child: ListTile(title: Text(complaint.title), subtitle: Text(complaint.location), trailing: Chip(label: Text(complaint.status)),));
              },
            );
          }
        )
      ],
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
     return Row(
      children: [
        Icon(icon, color: Colors.grey[600], size: 20),
        const SizedBox(width: 16),
        Text(label, style: TextStyle(color: Colors.grey[700], fontWeight: FontWeight.bold)),
        const Spacer(),
        Text(value),
      ],
    );
  }
}

