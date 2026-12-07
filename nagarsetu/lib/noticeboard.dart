import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

// --- Data Model for a Notice ---
class Notice {
  final String title;
  final String date;
  final String category;
  final String content;
  final Color categoryColor;

  Notice({
    required this.title,
    required this.date,
    required this.category,
    required this.content,
    required this.categoryColor,
  });

  // Helper to map category strings to their corresponding colors
  static Color _getCategoryColor(String category) {
    switch (category) {
      case 'Water Dept.':
        return Colors.blue;
      case 'Public Works':
        return Colors.orange;
      case 'Health Dept.':
        return Colors.green;
      case 'Sanitation':
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }

  // Factory constructor to create a Notice object from a Firestore document
  factory Notice.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    String formattedDate = 'Date unknown';
    if (data['createdAt'] != null) {
      final timestamp = data['createdAt'] as Timestamp;
      formattedDate = DateFormat('MMMM dd, yyyy').format(timestamp.toDate());
    }

    return Notice(
      title: data['title'] ?? 'No Title',
      date: formattedDate,
      category: data['category'] ?? 'General',
      content: data['content'] ?? 'No Content Provided',
      categoryColor: _getCategoryColor(data['category'] ?? 'General'),
    );
  }
}

// --- The Functional Notice Board Screen ---
class NoticeBoardScreen extends StatefulWidget {
  const NoticeBoardScreen({super.key});

  @override
  State<NoticeBoardScreen> createState() => _NoticeBoardScreenState();
}

class _NoticeBoardScreenState extends State<NoticeBoardScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  List<Notice> _notices = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchNotices();
  }

  // --- Fetches notices from the 'notices' collection in Firestore ---
  Future<void> _fetchNotices() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final snapshot = await _firestore
          .collection('notices')
          .orderBy('createdAt', descending: true)
          .get();

      final notices =
          snapshot.docs.map((doc) => Notice.fromFirestore(doc)).toList();

      if (mounted) {
        setState(() {
          _notices = notices;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load notices: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Notice Board',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold, color: const Color(0xFF333333)),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _fetchNotices,
              child: _notices.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.folder_off_outlined,
                              size: 60, color: Colors.grey[300]),
                          const SizedBox(height: 16),
                          Text(
                            'No notices have been posted.',
                            style: TextStyle(
                                color: Colors.grey[600], fontSize: 16),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16.0),
                      itemCount: _notices.length,
                      itemBuilder: (context, index) {
                        return _NoticeCard(notice: _notices[index]);
                      },
                    ),
            ),
    );
  }
}

// --- Reusable Notice Card Widget ---
class _NoticeCard extends StatelessWidget {
  final Notice notice;

  const _NoticeCard({required this.notice});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: Colors.white,
      shadowColor: Colors.black.withOpacity(0.05),
      margin: const EdgeInsets.only(bottom: 16.0),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            CupertinoPageRoute(
              builder: (context) => _NoticeDetailScreen(notice: notice),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: notice.categoryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      notice.category,
                      style: TextStyle(
                          color: notice.categoryColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    notice.date,
                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                notice.title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold, height: 1.4),
              ),
              const SizedBox(height: 8),
              Text(
                notice.content,
                style: TextStyle(
                  color: Colors.grey[700],
                  fontSize: 14,
                  height: 1.5,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Notice Detail Screen Widget ---
class _NoticeDetailScreen extends StatelessWidget {
  final Notice notice;

  const _NoticeDetailScreen({required this.notice});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: const Color(0xFF333333),
        title: Text(
          notice.category,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              notice.date,
              style: TextStyle(color: Colors.grey[600], fontSize: 14),
            ),
            const SizedBox(height: 8),
            Text(
              notice.title,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold, color: const Color(0xFF333333)),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: notice.categoryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                notice.category,
                style: TextStyle(
                    color: notice.categoryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12),
              ),
            ),
            const Divider(height: 32),
            Text(
              notice.content,
              style: TextStyle(
                color: Colors.grey[800],
                fontSize: 16,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

